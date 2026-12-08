import AppKit
import Foundation
import Observation

public enum DemoPreset: String, CaseIterable, Identifiable, Sendable {
    case onIt
    case teamWork
    case yourTurn
    case overToYou
    case allSet
    case checkIn
    case stillThere
    case multiSession
    case idle

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .onIt: return "on it."
        case .teamWork: return "team work."
        case .yourTurn: return "your turn."
        case .overToYou: return "over to you."
        case .allSet: return "all set."
        case .checkIn: return "check in."
        case .stillThere: return "still there?"
        case .multiSession: return "多会话并发"
        case .idle: return "待机画面"
        }
    }
}

struct CollectionBatch: Sendable {
    var sessions: [AgentSession]
    var stats: DailyStats

    init(sessions: [AgentSession] = [], stats: DailyStats = DailyStats()) {
        self.sessions = sessions
        self.stats = stats
    }
}

@MainActor
@Observable
public final class FizzBoxStore {
    public var snapshot: FizzBoxSnapshot {
        didSet {
            if persistChanges {
                savePairingCode(snapshot.pairingCode)
            }
            publishMirrorSnapshot()
        }
    }

    public var preferences: FizzBoxPreferences {
        didSet {
            if persistChanges {
                persistPreferences()
            }
            if preferences != oldValue {
                publishMirrorSnapshot()
            }
        }
    }

    public var hookStatus: HookStatus
    public var isDemoMode: Bool {
        get { preferences.demoMode }
        set { preferences.demoMode = newValue }
    }
    public var selectedSessionID: String? {
        get { snapshot.selectedSessionID }
        set { snapshot.selectedSessionID = newValue }
    }
    public var isCubeVisible: Bool = true
    public var activeDemoPreset: DemoPreset = .multiSession
    public var octopusActionTrigger: OctopusActionTrigger? = nil

    private let t3Collector: T3CodeCollector
    private let codexCollector: CodexCollector
    private let antigravityCollector: AntigravityCollector
    private let hookInstaller: HookInstaller
    private let systemMetrics: SystemMetrics
    private let defaults: UserDefaults
    private let persistChanges: Bool
    private let preferredPort: Int
    private let pollInterval: TimeInterval
    private let snapshotBox: SnapshotBox
    private let htmlProviderBox = HTMLProviderBox(provider: { LocalServer.defaultHTML })

    private var server: LocalServer?
    private var pollingTask: Task<Void, Never>?
    private var isStarted = false
    private var hookSessions: [String: AgentSession] = [:]
    private var lastCollection = CollectionBatch()
    private var manualUrgentSelectionID: String?

    private static let preferencesKey = "com.fizzbox.preferences.v1"
    private static let pairingCodeKey = "com.fizzbox.pairingCode.v1"
    private static let hookTTL: TimeInterval = 15 * 60
    private static let stillThereInterval: TimeInterval = 5 * 60

    public init(
        snapshot: FizzBoxSnapshot = FizzBoxSnapshot(),
        preferences: FizzBoxPreferences = FizzBoxPreferences(),
        hookStatus: HookStatus = HookStatus(),
        t3Collector: T3CodeCollector = T3CodeCollector(),
        codexCollector: CodexCollector = CodexCollector(),
        antigravityCollector: AntigravityCollector = AntigravityCollector(),
        hookInstaller: HookInstaller = HookInstaller(),
        systemMetrics: SystemMetrics = SystemMetrics(),
        defaults: UserDefaults = .standard,
        loadPersistedState: Bool = true,
        preferredPort: Int = 41731,
        pollInterval: TimeInterval = 1.5
    ) {
        let looksLikeFreshStore = snapshot.sessions.isEmpty
            && snapshot.selectedSessionID == nil
            && snapshot.pairingCode == "000000"
            && preferences == FizzBoxPreferences()
            && hookStatus == HookStatus()
        let shouldLoad = loadPersistedState && looksLikeFreshStore

        var resolvedPreferences = preferences
        if shouldLoad,
           let data = defaults.data(forKey: Self.preferencesKey),
           let stored = try? JSONDecoder().decode(FizzBoxPreferences.self, from: data) {
            resolvedPreferences = stored
            // Cold launch should always resume live agent monitoring rather than
            // starting with an empty demo snapshot.
            resolvedPreferences.demoMode = false
        }

        var resolvedSnapshot = snapshot
        if looksLikeFreshStore {
            if loadPersistedState,
               let storedCode = defaults.string(forKey: Self.pairingCodeKey),
               storedCode.count == 6,
               storedCode.allSatisfy(\.isNumber) {
                resolvedSnapshot.pairingCode = storedCode
            } else {
                resolvedSnapshot.pairingCode = Self.randomPairingCode()
                if loadPersistedState {
                    defaults.set(resolvedSnapshot.pairingCode, forKey: Self.pairingCodeKey)
                }
            }
        }

        let resolvedHookStatus = hookStatus == HookStatus()
            ? hookInstaller.detectStatus()
            : hookStatus

        self.snapshot = resolvedSnapshot
        self.preferences = resolvedPreferences
        self.hookStatus = resolvedHookStatus
        self.t3Collector = t3Collector
        self.codexCollector = codexCollector
        self.antigravityCollector = antigravityCollector
        self.hookInstaller = hookInstaller
        self.systemMetrics = systemMetrics
        self.defaults = defaults
        self.persistChanges = loadPersistedState
        self.preferredPort = preferredPort
        self.pollInterval = max(0.1, pollInterval)
        self.snapshotBox = SnapshotBox(snapshot: resolvedSnapshot)
    }

    private func publishMirrorSnapshot() {
        var mirrorSnapshot = snapshot
        mirrorSnapshot.preferences = preferences
        snapshotBox.set(mirrorSnapshot)
        if isStarted {
            server?.broadcast(snapshot: mirrorSnapshot)
        }
    }

    public func start() {
        guard !isStarted else { return }
        isStarted = true
        publishMirrorSnapshot()

        let snapshotBox = snapshotBox
        let htmlProviderBox = htmlProviderBox
        let server = LocalServer(
            preferredPort: preferredPort,
            snapshotProvider: { snapshotBox.get() },
            htmlProvider: { htmlProviderBox.get() },
            pairingCodeProvider: { snapshotBox.get().pairingCode },
            onEvent: { [weak self] event in
                Task { @MainActor [weak self] in
                    self?.handleIngest(event)
                }
            }
        )

        do {
            let port = try server.start()
            self.server = server
            var updated = snapshot
            updated.serverPort = port
            updated.lanURL = server.computeLANURL(port: port)
            updated.generatedAt = Date()
            snapshot = updated
        } catch {
            hookStatus.lastMessage = "Local server: \(error.localizedDescription)"
        }

        let pipeline = CollectionPipeline(
            t3: t3Collector,
            codex: codexCollector,
            antigravity: antigravityCollector,
            metrics: systemMetrics
        )
        let interval = UInt64(max(0, pollInterval) * 1_000_000_000)
        pollingTask = Task { [weak self] in
            guard let self else { return }
            await self.refresh(pipeline: pipeline)
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: interval)
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                await self.refresh(pipeline: pipeline)
            }
        }
    }

    public func stop() {
        pollingTask?.cancel()
        pollingTask = nil
        server?.stop()
        server = nil
        isStarted = false
    }

    public func configureHTMLProvider(_ provider: @escaping @Sendable () -> String) {
        htmlProviderBox.set(provider)
    }

    public func selectNextSession() {
        guard !snapshot.sessions.isEmpty else { return }
        guard let currentID = snapshot.activeSession?.id,
              let idx = snapshot.sessions.firstIndex(where: { $0.id == currentID }) else {
            selectSession(id: snapshot.sessions.first?.id)
            return
        }
        let next = (idx + 1) % snapshot.sessions.count
        selectSession(id: snapshot.sessions[next].id)
    }

    public func selectPreviousSession() {
        guard !snapshot.sessions.isEmpty else { return }
        guard let currentID = snapshot.activeSession?.id,
              let idx = snapshot.sessions.firstIndex(where: { $0.id == currentID }) else {
            selectSession(id: snapshot.sessions.first?.id)
            return
        }
        let prev = (idx - 1 + snapshot.sessions.count) % snapshot.sessions.count
        selectSession(id: snapshot.sessions[prev].id)
    }

    public func selectSession(id: String?) {
        snapshot.selectedSessionID = id
        if let id,
           let session = snapshot.sessions.first(where: { $0.id == id }),
           session.status.isUrgent {
            manualUrgentSelectionID = id
        } else {
            manualUrgentSelectionID = nil
        }
    }

    public func cycleWorkTheme() {
        let all = WorkScreenTheme.allCases
        guard let idx = all.firstIndex(of: preferences.workTheme) else { return }
        preferences.workTheme = all[(idx + 1) % all.count]
        preferences.pinnedIdleTheme = nil
    }

    public func cycleIdleTheme() {
        let all = IdleScreenTheme.allCases
        guard let idx = all.firstIndex(of: preferences.idleTheme) else { return }
        preferences.idleTheme = all[(idx + 1) % all.count]
    }

    public func selectWorkTheme(_ theme: WorkScreenTheme) {
        preferences.workTheme = theme
        preferences.pinnedIdleTheme = nil
    }

    public func selectIdleTheme(_ theme: IdleScreenTheme) {
        preferences.idleTheme = theme
        if !snapshot.isIdle {
            preferences.pinnedIdleTheme = theme
        }
    }

    /// Cycles cleanly across all 10 available cube screens (`4 work + 6 idle`).
    public func cycleDisplayScreen() {
        if snapshot.isIdle {
            preferences.pinnedIdleTheme = nil
            cycleIdleTheme()
            return
        }

        let workAll = WorkScreenTheme.allCases
        let idleAll = IdleScreenTheme.allCases

        if let pinnedIdle = preferences.pinnedIdleTheme,
           let idleIdx = idleAll.firstIndex(of: pinnedIdle) {
            if idleIdx + 1 < idleAll.count {
                let nextIdle = idleAll[idleIdx + 1]
                preferences.pinnedIdleTheme = nextIdle
                preferences.idleTheme = nextIdle
            } else {
                preferences.pinnedIdleTheme = nil
                preferences.workTheme = workAll.first ?? .glanceCard
            }
        } else {
            let currentIdx = workAll.firstIndex(of: preferences.workTheme) ?? 0
            if currentIdx + 1 < workAll.count {
                preferences.workTheme = workAll[currentIdx + 1]
            } else if let firstIdle = idleAll.first {
                preferences.pinnedIdleTheme = firstIdle
                preferences.idleTheme = firstIdle
            }
        }
    }

    public func toggleHeroIndicatorStyle() {
        let styles = HeroIndicatorStyle.allCases
        if let index = styles.firstIndex(of: preferences.heroIndicatorStyle) {
            preferences.heroIndicatorStyle = styles[(index + 1) % styles.count]
        }
        if !snapshot.isIdle {
            preferences.pinnedIdleTheme = nil
            preferences.workTheme = .glanceCard
        }
    }

    public func triggerOctopusAction(_ action: OctopusPokeAction) {
        octopusActionTrigger = OctopusActionTrigger(action: action)
    }

    public func focusSession(_ session: AgentSession) {
        if session.status.isUrgent {
            manualUrgentSelectionID = session.id
        }
        let bundleID = session.targetBundleID ?? session.agent.defaultBundleID
        guard let bundleID else { return }
        if let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first {
            app.activate(options: [.activateAllWindows])
        } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    public func setDemoPreset(_ preset: DemoPreset) {
        activeDemoPreset = preset
        preferences.demoMode = true
        manualUrgentSelectionID = nil
        snapshot = Self.makeDemoSnapshot(
            preset: preset,
            port: snapshot.serverPort,
            lanURL: snapshot.lanURL,
            pairingCode: snapshot.pairingCode
        )
    }

    public func toggleDemoMode() {
        preferences.demoMode.toggle()
        if preferences.demoMode {
            setDemoPreset(activeDemoPreset)
        } else {
            manualUrgentSelectionID = nil
            Task { @MainActor [weak self] in
                guard let self, self.isStarted else { return }
                let pipeline = CollectionPipeline(
                    t3: self.t3Collector,
                    codex: self.codexCollector,
                    antigravity: self.antigravityCollector,
                    metrics: self.systemMetrics
                )
                await self.refresh(pipeline: pipeline)
            }
        }
    }

    public func installClaudeHooks() {
        do {
            try hookInstaller.installClaudeHooks()
            hookStatus = hookInstaller.detectStatus()
            hookStatus.lastMessage = "Claude Code hooks installed."
        } catch {
            hookStatus = hookInstaller.detectStatus()
            hookStatus.lastMessage = error.localizedDescription
        }
    }

    public func uninstallClaudeHooks() {
        do {
            try hookInstaller.uninstallClaudeHooks()
            hookStatus = hookInstaller.detectStatus()
            hookStatus.lastMessage = "Claude Code hooks removed."
        } catch {
            hookStatus = hookInstaller.detectStatus()
            hookStatus.lastMessage = error.localizedDescription
        }
    }

    public func installCursorHooks() {
        do {
            try hookInstaller.installCursorHooks()
            hookStatus = hookInstaller.detectStatus()
            hookStatus.lastMessage = "Cursor hooks installed."
        } catch {
            hookStatus = hookInstaller.detectStatus()
            hookStatus.lastMessage = error.localizedDescription
        }
    }

    public func uninstallCursorHooks() {
        do {
            try hookInstaller.uninstallCursorHooks()
            hookStatus = hookInstaller.detectStatus()
            hookStatus.lastMessage = "Cursor hooks removed."
        } catch {
            hookStatus = hookInstaller.detectStatus()
            hookStatus.lastMessage = error.localizedDescription
        }
    }

    public func regeneratePairingCode() {
        snapshot.pairingCode = Self.randomPairingCode()
        if persistChanges {
            savePairingCode(snapshot.pairingCode)
        }
    }

    public static func preview(status: AgentStatus) -> FizzBoxStore {
        let preset: DemoPreset
        switch status {
        case .onIt: preset = .onIt
        case .teamWork: preset = .teamWork
        case .yourTurn: preset = .yourTurn
        case .overToYou: preset = .overToYou
        case .allSet: preset = .allSet
        case .checkIn: preset = .checkIn
        case .stillThere: preset = .stillThere
        case .idle: preset = .idle
        }
        let store = FizzBoxStore(loadPersistedState: false)
        store.setDemoPreset(preset)
        return store
    }

    public static func demoStore() -> FizzBoxStore {
        let store = FizzBoxStore(loadPersistedState: false)
        store.setDemoPreset(.multiSession)
        return store
    }

    func applyCollection(_ batch: CollectionBatch, now: Date = Date()) {
        lastCollection = batch
        pruneHookSessions(now: now)

        var sessions = batch.sessions + Array(hookSessions.values)
        sessions = deduplicated(sessions)
        for index in sessions.indices where sessions[index].status == .onIt {
            let session = sessions[index]
            if !(session.source == .t3Code && session.isSubagent),
               now.timeIntervalSince(session.updatedAt) > Self.stillThereInterval {
                sessions[index].status = .stillThere
            }
        }
        sessions.sort(by: Self.sortSessions)

        var stats = batch.stats
        let todaysHooks = hookSessions.values.filter {
            CollectorParsing.isToday($0.updatedAt, now: now)
        }
        stats.activeSessionsToday += todaysHooks.count
        stats.completedCount += todaysHooks.filter { $0.status == .allSet }.count
        stats.askedYouCount += todaysHooks.filter { $0.status.isAskingUser }.count

        let previousSelection = snapshot.selectedSessionID
        let selected = resolvedSelection(
            sessions: sessions,
            previousSelection: previousSelection
        )

        snapshot = FizzBoxSnapshot(
            generatedAt: now,
            sessions: sessions,
            selectedSessionID: selected,
            stats: stats,
            serverPort: snapshot.serverPort,
            lanURL: snapshot.lanURL,
            pairingCode: snapshot.pairingCode
        )
    }

    private func refresh(pipeline: CollectionPipeline) async {
        guard isStarted, !preferences.demoMode else { return }
        let now = Date()
        let batch = await Task.detached(priority: .utility) {
            pipeline.collect(now: now)
        }.value
        guard isStarted, !Task.isCancelled, !preferences.demoMode else { return }
        applyCollection(batch, now: now)
    }

    private func handleIngest(_ event: IngestEvent) {
        guard !preferences.demoMode else { return }
        let now = Date()
        pruneHookSessions(now: now)

        let timestamp = event.timestamp ?? now
        let agent = CollectorParsing.agentKind(from: [
            event.agent,
            event.sessionId,
            event.title
        ])
        let sessionID = event.sessionId?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty ?? "default"
        let id = "hook-\(agent.rawValue)-\(sessionID)"
        if let existing = hookSessions[id], timestamp < existing.updatedAt {
            return
        }

        let status = status(for: event)
        let summary = CollectorParsing.sanitizeSummary(event.promptSummary)
        let cwd = event.cwd
        let projectName = event.projectName
            ?? CollectorParsing.projectName(fromPath: cwd)
        let existing = hookSessions[id]
        let title = CollectorParsing.sanitizeSummary(event.title)
            ?? summary
            ?? existing?.title
            ?? "\(agent.displayName) session"
        let startedAt = existing?.startedAt ?? timestamp
        let completedAt = status == .allSet || status == .checkIn ? timestamp : nil
        let source: SessionSource
        switch agent {
        case .claude: source = .claudeHook
        case .cursor: source = .cursorHook
        default: source = .customHTTP
        }

        hookSessions[id] = AgentSession(
            id: id,
            agent: agent,
            source: source,
            status: status,
            title: title,
            projectName: projectName,
            promptSummary: summary,
            startedAt: startedAt,
            updatedAt: timestamp,
            completedAt: completedAt,
            durationSeconds: completedAt.map { max(0, Int($0.timeIntervalSince(startedAt))) },
            targetBundleID: agent.defaultBundleID,
            workspacePath: cwd
        )
        applyCollection(lastCollection, now: now)
    }

    private func status(for event: IngestEvent) -> AgentStatus {
        if let raw = event.status?.lowercased() {
            switch raw {
            case "on_it", "running", "in_progress", "busy", "working":
                return .onIt
            case "your_turn", "permission", "approval_required", "confirm":
                return .yourTurn
            case "over_to_you", "question", "waiting_for_input":
                return .overToYou
            case "all_set", "complete", "completed", "done":
                return .allSet
            case "check_in", "failed", "failure", "error":
                return .checkIn
            case "still_there":
                return .stillThere
            default:
                break
            }
        }

        let name = (event.event ?? "").lowercased()
        let detail = [event.title, event.promptSummary, event.toolName]
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()

        if name.contains("stopfailure")
            || name.contains("failure")
            || name.contains("error") {
            return .checkIn
        }
        if name.contains("permission")
            || name.contains("approval")
            || name.contains("confirm") {
            return .yourTurn
        }
        if name.contains("question")
            || name.contains("request_user_input")
            || (name.contains("notification") && detail.contains("question")) {
            return .overToYou
        }
        if name.contains("stop")
            || name.contains("sessionend")
            || name.contains("session_end")
            || name.contains("complete") {
            return .allSet
        }
        if name.contains("notification") {
            return .yourTurn
        }
        return .onIt
    }

    private func pruneHookSessions(now: Date) {
        hookSessions = hookSessions.filter {
            now.timeIntervalSince($0.value.updatedAt) <= Self.hookTTL
        }
    }

    private func deduplicated(_ sessions: [AgentSession]) -> [AgentSession] {
        let t3Sessions = sessions.filter { $0.source == .t3Code }
        return sessions.filter { session in
            guard session.source == .codexLocal || session.source == .antigravityLocal,
                  let path = CollectorParsing.normalizedWorkspacePath(session.workspacePath) else {
                return true
            }
            let richerMatch = t3Sessions.contains { t3 in
                guard t3.agent == session.agent,
                      CollectorParsing.normalizedWorkspacePath(t3.workspacePath) == path else {
                    return false
                }
                return abs(t3.updatedAt.timeIntervalSince(session.updatedAt)) <= 10 * 60
            }
            return !richerMatch
        }
    }

    private func resolvedSelection(
        sessions: [AgentSession],
        previousSelection: String?
    ) -> String? {
        if let manualUrgentSelectionID,
           sessions.contains(where: { $0.id == manualUrgentSelectionID && $0.status.isUrgent }) {
            return manualUrgentSelectionID
        }
        manualUrgentSelectionID = nil

        let previous = sessions.first { $0.id == previousSelection }
        if preferences.autoRotateSessions, let urgent = sessions.first(where: { $0.status.isUrgent }) {
            if previous == nil || !previous!.status.isUrgent {
                return urgent.id
            }
            if urgent.status.priority > previous!.status.priority {
                return urgent.id
            }
        }
        if let previous {
            return previous.id
        }
        return sessions.first?.id
    }

    private func persistPreferences() {
        guard let data = try? JSONEncoder().encode(preferences) else { return }
        defaults.set(data, forKey: Self.preferencesKey)
    }

    private func savePairingCode(_ code: String) {
        guard code.count == 6, code.allSatisfy(\.isNumber) else { return }
        defaults.set(code, forKey: Self.pairingCodeKey)
    }

    private static func sortSessions(_ lhs: AgentSession, _ rhs: AgentSession) -> Bool {
        if lhs.status.priority != rhs.status.priority {
            return lhs.status.priority > rhs.status.priority
        }
        if lhs.updatedAt != rhs.updatedAt {
            return lhs.updatedAt > rhs.updatedAt
        }
        return lhs.id < rhs.id
    }

    private static func randomPairingCode() -> String {
        String(format: "%06d", Int.random(in: 0...999_999))
    }

    public static func makeDemoSnapshot(
        preset: DemoPreset,
        port: Int = 41731,
        lanURL: String? = "http://192.168.1.42:41731",
        pairingCode: String = "482910"
    ) -> FizzBoxSnapshot {
        let now = Date()
        let sessions: [AgentSession]
        switch preset {
        case .onIt:
            sessions = [
                AgentSession(
                    id: "demo-on-it",
                    agent: .claude,
                    source: .t3Code,
                    status: .onIt,
                    title: "聊天本地优先缓存",
                    projectName: "fizzbox",
                    startedAt: now.addingTimeInterval(-125),
                    updatedAt: now,
                    orchestratedByT3: true,
                    targetBundleID: AgentKind.t3.defaultBundleID
                )
            ]
        case .teamWork:
            sessions = [
                AgentSession(
                    id: "demo-team-work",
                    agent: .codex,
                    source: .demo,
                    status: .teamWork,
                    title: "重构支付接口",
                    projectName: "fizzbox",
                    startedAt: now.addingTimeInterval(-720),
                    orchestratedByT3: true,
                    activeSubagentCount: 2
                )
            ]
        case .yourTurn:
            sessions = [
                AgentSession(
                    id: "demo-your-turn",
                    agent: .claude,
                    source: .t3Code,
                    status: .yourTurn,
                    title: "迁移测试环境的数据库",
                    projectName: "frontend / 2d",
                    promptSummary: "要在 staging 执行迁移吗？",
                    startedAt: now.addingTimeInterval(-1080),
                    updatedAt: now,
                    orchestratedByT3: true,
                    targetBundleID: AgentKind.t3.defaultBundleID
                )
            ]
        case .overToYou:
            sessions = [
                AgentSession(
                    id: "demo-over-to-you",
                    agent: .codex,
                    source: .t3Code,
                    status: .overToYou,
                    title: "确认认证中间件策略",
                    projectName: "api-gateway",
                    promptSummary: "要启用 JWT 刷新令牌轮换吗？",
                    startedAt: now.addingTimeInterval(-340),
                    updatedAt: now,
                    orchestratedByT3: true,
                    targetBundleID: AgentKind.t3.defaultBundleID
                )
            ]
        case .allSet:
            sessions = [
                AgentSession(
                    id: "demo-all-set",
                    agent: .cursor,
                    source: .cursorHook,
                    status: .allSet,
                    title: "发布更新说明",
                    projectName: "release-notes",
                    startedAt: now.addingTimeInterval(-2520),
                    updatedAt: now,
                    completedAt: now,
                    durationSeconds: 2520,
                    targetBundleID: AgentKind.cursor.defaultBundleID
                )
            ]
        case .checkIn:
            sessions = [
                AgentSession(
                    id: "demo-check-in",
                    agent: .antigravity,
                    source: .t3Code,
                    status: .checkIn,
                    title: "重构支付接口",
                    projectName: "checkout-core",
                    promptSummary: "Webhook 签名单元测试未通过",
                    startedAt: now.addingTimeInterval(-380),
                    updatedAt: now,
                    completedAt: now,
                    durationSeconds: 380,
                    orchestratedByT3: true,
                    targetBundleID: AgentKind.t3.defaultBundleID
                )
            ]
        case .stillThere:
            sessions = [
                AgentSession(
                    id: "demo-still-there",
                    agent: .codex,
                    source: .codexLocal,
                    status: .stillThere,
                    title: "清理电脑垃圾",
                    projectName: "system-tools",
                    startedAt: now.addingTimeInterval(-420),
                    updatedAt: now.addingTimeInterval(-320),
                    targetBundleID: AgentKind.codex.defaultBundleID
                )
            ]
        case .multiSession:
            sessions = [
                AgentSession(
                    id: "demo-m1",
                    agent: .claude,
                    source: .t3Code,
                    status: .yourTurn,
                    title: "迁移测试环境的数据库",
                    projectName: "frontend / 2d",
                    promptSummary: "要在 staging 执行迁移吗？",
                    startedAt: now.addingTimeInterval(-1080),
                    updatedAt: now,
                    orchestratedByT3: true,
                    targetBundleID: AgentKind.t3.defaultBundleID
                ),
                AgentSession(
                    id: "demo-m2",
                    agent: .codex,
                    source: .t3Code,
                    status: .onIt,
                    title: "重构支付接口",
                    projectName: "fizzbox",
                    startedAt: now.addingTimeInterval(-135),
                    updatedAt: now,
                    orchestratedByT3: true,
                    isSubagent: true,
                    targetBundleID: AgentKind.t3.defaultBundleID
                ),
                AgentSession(
                    id: "demo-m3",
                    agent: .antigravity,
                    source: .t3Code,
                    status: .overToYou,
                    title: "选择方屏动效配色方案",
                    projectName: "fizzbox-ui",
                    promptSummary: "使用暗黑翻面还是满屏橙色？",
                    startedAt: now.addingTimeInterval(-260),
                    updatedAt: now,
                    orchestratedByT3: true,
                    isSubagent: true,
                    targetBundleID: AgentKind.t3.defaultBundleID
                ),
                AgentSession(
                    id: "demo-m4",
                    agent: .cursor,
                    source: .cursorHook,
                    status: .allSet,
                    title: "发布更新说明",
                    projectName: "docs",
                    startedAt: now.addingTimeInterval(-2520),
                    updatedAt: now.addingTimeInterval(-40),
                    completedAt: now.addingTimeInterval(-40),
                    durationSeconds: 2520,
                    targetBundleID: AgentKind.cursor.defaultBundleID
                )
            ]
        case .idle:
            sessions = []
        }

        return FizzBoxSnapshot(
            generatedAt: now,
            sessions: sessions,
            selectedSessionID: sessions.first?.id,
            stats: DailyStats(
                completedCount: 9,
                askedYouCount: 2,
                activeSessionsToday: 7,
                cpuUsagePercent: 34
            ),
            serverPort: port,
            lanURL: lanURL,
            pairingCode: pairingCode
        )
    }
}

private struct CollectionPipeline: Sendable {
    let t3: T3CodeCollector
    let codex: CodexCollector
    let antigravity: AntigravityCollector
    let metrics: SystemMetrics

    func collect(now: Date) -> CollectionBatch {
        let t3Result = t3.collect(now: now)
        let codexResult = codex.collect(now: now)
        let antigravityResult = antigravity.collect(now: now)
        let stats = DailyStats(
            completedCount: t3Result.completedCount
                + codexResult.completedCount
                + antigravityResult.completedCount,
            askedYouCount: t3Result.askedYouCount
                + codexResult.askedYouCount
                + antigravityResult.askedYouCount,
            activeSessionsToday: t3Result.activeSessionsToday
                + codexResult.activeSessionsToday
                + antigravityResult.activeSessionsToday,
            cpuUsagePercent: metrics.sampleCPUUsage()
        )
        return CollectionBatch(
            sessions: t3Result.sessions + codexResult.sessions + antigravityResult.sessions,
            stats: stats
        )
    }
}

private final class SnapshotBox: @unchecked Sendable {
    private let lock = NSLock()
    private var snapshot: FizzBoxSnapshot

    init(snapshot: FizzBoxSnapshot) {
        self.snapshot = snapshot
    }

    func get() -> FizzBoxSnapshot {
        lock.lock()
        defer { lock.unlock() }
        return snapshot
    }

    func set(_ snapshot: FizzBoxSnapshot) {
        lock.lock()
        self.snapshot = snapshot
        lock.unlock()
    }
}

private final class HTMLProviderBox: @unchecked Sendable {
    private let lock = NSLock()
    private var provider: LocalServer.HTMLProvider

    init(provider: @escaping LocalServer.HTMLProvider) {
        self.provider = provider
    }

    func get() -> String {
        lock.lock()
        let provider = provider
        lock.unlock()
        return provider()
    }

    func set(_ provider: @escaping LocalServer.HTMLProvider) {
        lock.lock()
        self.provider = provider
        lock.unlock()
    }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}
