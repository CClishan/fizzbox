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

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .onIt: return "on it."
        case .teamWork: return "team work."
        case .yourTurn: return "your turn."
        case .overToYou: return "over to you."
        case .allSet: return "all set."
        case .checkIn: return "check in."
        case .stillThere: return "still there?"
        case .multiSession: return "Multi"
        case .idle: return "Idle"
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
            if persistChanges, snapshot.pairingCode != oldValue.pairingCode {
                savePairingCode(snapshot.pairingCode)
            }
            if !snapshot.hasSameDisplayState(as: oldValue) {
                publishMirrorSnapshot()
            }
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
    public var updateState: AppUpdateState = .idle(currentVersion: AppUpdateChecker.currentAppVersion)
    public var activeDemoPreset: DemoPreset = .multiSession
    public var octopusActionTrigger: OctopusActionTrigger? = nil
    public var isDisplayAwake: Bool = true

    private let t3Collector: T3CodeCollector
    private let codexCollector: CodexCollector
    private let antigravityCollector: AntigravityCollector
    private let usageCollector: UsageTelemetryCollector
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
    private var directoryWatchers: [DirectoryWatcher] = []
    private var isStarted = false
    private var refreshInFlight = false
    private var pendingRefresh = false
    private var lastCPUSampleAt: Date?
    private var hookSessions: [String: AgentSession] = [:]
    private var lastCollection = CollectionBatch()
    private var manualUrgentSelectionID: String?
    private var cachedUsageSnapshot: UsageDashboardSnapshot?
    private var lastUsageRefreshAt: Date?
    private var usageRefreshInFlight = false
    private var lastUpdateCheckAt: Date?
    private var updateCheckTask: Task<Void, Never>?

    private static let preferencesKey = "com.fizzbox.preferences.v1"
    private static let pairingCodeKey = "com.fizzbox.pairingCode.v1"
    private static let hookTTL: TimeInterval = 15 * 60
    private static let stillThereInterval: TimeInterval = 5 * 60
    private let usageRefreshInterval: TimeInterval = 30.0

    public init(
        snapshot: FizzBoxSnapshot = FizzBoxSnapshot(),
        preferences: FizzBoxPreferences = FizzBoxPreferences(),
        hookStatus: HookStatus = HookStatus(),
        t3Collector: T3CodeCollector = T3CodeCollector(),
        codexCollector: CodexCollector = CodexCollector(),
        antigravityCollector: AntigravityCollector = AntigravityCollector(),
        usageCollector: UsageTelemetryCollector = UsageTelemetryCollector(),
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
        self.usageCollector = usageCollector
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
            hookInstaller.writeRuntimePort(port)
            var updated = snapshot
            updated.serverPort = port
            updated.lanURL = server.computeLANURL(port: port)
            updated.generatedAt = Date()
            snapshot = updated
        } catch {
            hookStatus.lastMessage = "Local server: \(error.localizedDescription)"
        }

        startDirectoryWatchers()
        let pipeline = makePipeline()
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

        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
            && !Bundle.main.bundlePath.hasSuffix("xctest")
            && ProcessInfo.processInfo.processName != "swiftpm-testing-helper" {
            updateCheckTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled, let self else { return }
                self.updateCheckTask = nil
                self.checkForUpdates()
            }
        }
    }

    public func stop() {
        pollingTask?.cancel()
        pollingTask = nil
        updateCheckTask?.cancel()
        updateCheckTask = nil
        directoryWatchers.forEach { $0.stop() }
        directoryWatchers.removeAll()
        server?.stop()
        server = nil
        hookInstaller.removeRuntimePort()
        isStarted = false
    }

    public func checkForUpdates(force: Bool = false) {
        if !force {
            if updateCheckTask != nil { return }
            if let lastUpdateCheckAt,
               Date().timeIntervalSince(lastUpdateCheckAt) < 14_400 {
                return
            }
        }

        updateCheckTask?.cancel()
        lastUpdateCheckAt = Date()
        let version = AppUpdateChecker.currentAppVersion
        updateState = .checking(currentVersion: version)
        updateCheckTask = Task { [weak self] in
            let state = await AppUpdateChecker.fetchLatestState(currentVersion: version)
            guard !Task.isCancelled, let self else { return }
            self.updateState = state
            self.updateCheckTask = nil
        }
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
        preferences.cubeUsageOverlay = .none
    }

    public func selectIdleTheme(_ theme: IdleScreenTheme) {
        preferences.idleTheme = theme
        preferences.cubeUsageOverlay = .none
        if !snapshot.isIdle {
            preferences.pinnedIdleTheme = theme
        }
    }

    public func cycleCubeUsageOverlay() {
        let all = CubeUsageOverlayMode.allCases
        guard let index = all.firstIndex(of: preferences.cubeUsageOverlay) else {
            preferences.cubeUsageOverlay = .none
            return
        }
        preferences.cubeUsageOverlay = all[(index + 1) % all.count]
    }

    public func setCubeUsageOverlay(_ mode: CubeUsageOverlayMode) {
        preferences.cubeUsageOverlay = mode
    }

    public func toggleLanguage() {
        preferences.language = preferences.language == .zhHans ? .en : .zhHans
    }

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
        var demoSnapshot = Self.makeDemoSnapshot(
            preset: preset,
            port: snapshot.serverPort,
            lanURL: snapshot.lanURL,
            pairingCode: snapshot.pairingCode
        )
        demoSnapshot.usage = UsageDashboardSnapshot.demo(now: Date())
        snapshot = demoSnapshot
    }

    public func toggleDemoMode() {
        preferences.demoMode.toggle()
        if preferences.demoMode {
            setDemoPreset(activeDemoPreset)
        } else {
            manualUrgentSelectionID = nil
            snapshot.usage = cachedUsageSnapshot
            Task { @MainActor [weak self] in
                guard let self, self.isStarted else { return }
                await self.refresh(pipeline: self.makePipeline())
            }
        }
    }

    public func refreshUsageTelemetry() {
        let now = Date()
        if preferences.demoMode {
            snapshot.usage = UsageDashboardSnapshot.demo(now: now)
            return
        }
        lastUsageRefreshAt = nil
        launchUsageRefresh(now: now)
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
        let window = DayWindow(containing: now)
        let todaysHooks = hookSessions.values.filter {
            window.contains($0.updatedAt)
        }
        stats.activeSessionsToday += todaysHooks.count
        stats.completedCount += todaysHooks.filter { $0.status == .allSet }.count
        stats.askedYouCount += todaysHooks.filter { $0.status.isAskingUser }.count

        let previousSelection = snapshot.selectedSessionID
        let selected = resolvedSelection(
            sessions: sessions,
            previousSelection: previousSelection
        )

        var updated = FizzBoxSnapshot(
            generatedAt: now,
            sessions: sessions,
            selectedSessionID: selected,
            stats: stats,
            serverPort: snapshot.serverPort,
            lanURL: snapshot.lanURL,
            pairingCode: snapshot.pairingCode
        )
        updated.usage = preferences.demoMode
            ? UsageDashboardSnapshot.demo(now: now)
            : cachedUsageSnapshot
        if !updated.hasSameDisplayState(as: snapshot) {
            snapshot = updated
        }
    }

    private func refresh(pipeline: CollectionPipeline) async {
        guard isStarted, isDisplayAwake, !preferences.demoMode else { return }
        guard !refreshInFlight else {
            pendingRefresh = true
            return
        }
        refreshInFlight = true
        let now = Date()
        let sampleCPU = shouldSampleCPU(at: now)
        let previousCPU = snapshot.stats.cpuUsagePercent
        let batch = await Task.detached(priority: .utility) {
            await pipeline.collect(now: now, sampleCPU: sampleCPU, previousCPU: previousCPU)
        }.value
        refreshInFlight = false
        if sampleCPU {
            lastCPUSampleAt = now
        }
        guard isStarted, !Task.isCancelled, !preferences.demoMode else { return }
        applyCollection(batch, now: now)
        refreshUsageIfNeeded(now: now)
        if pendingRefresh {
            pendingRefresh = false
            await refresh(pipeline: makePipeline())
        }
    }

    private func refreshUsageIfNeeded(now: Date) {
        if preferences.demoMode {
            if snapshot.usage?.isDemoData != true {
                snapshot.usage = UsageDashboardSnapshot.demo(now: now)
            }
            return
        }
        if let lastUsageRefreshAt,
           now.timeIntervalSince(lastUsageRefreshAt) < usageRefreshInterval {
            return
        }
        launchUsageRefresh(now: now)
    }

    private func launchUsageRefresh(now: Date) {
        guard !usageRefreshInFlight else { return }
        usageRefreshInFlight = true
        lastUsageRefreshAt = now
        let collector = usageCollector
        Task { @MainActor [weak self] in
            let usage = await Task.detached(priority: .utility) {
                collector.collect(now: now)
            }.value
            guard let self else { return }
            self.usageRefreshInFlight = false
            guard !self.preferences.demoMode else { return }
            self.cachedUsageSnapshot = usage
            self.lastUsageRefreshAt = Date()
            if self.snapshot.usage != usage {
                self.snapshot.usage = usage
            }
        }
    }

    private func makePipeline() -> CollectionPipeline {
        CollectionPipeline(
            t3: t3Collector,
            codex: codexCollector,
            antigravity: antigravityCollector,
            metrics: systemMetrics
        )
    }

    private func shouldSampleCPU(at now: Date) -> Bool {
        let lavaActive = preferences.idleTheme == .lavaLamp
            && (snapshot.isIdle || preferences.pinnedIdleTheme == .lavaLamp)
        if lavaActive {
            return true
        }
        guard let lastCPUSampleAt else { return true }
        return now.timeIntervalSince(lastCPUSampleAt) >= 10
    }

    private func startDirectoryWatchers() {
        let databasePaths = [
            t3Collector.dbPath,
            codexCollector.dbPath
        ]
        var paths = Set(databasePaths.map { URL(fileURLWithPath: $0).deletingLastPathComponent().path })
        for path in databasePaths {
            if FileManager.default.fileExists(atPath: path) {
                paths.insert(path)
            }
            let wal = path + "-wal"
            if FileManager.default.fileExists(atPath: wal) {
                paths.insert(wal)
            }
        }
        for path in antigravityCollector.watchPaths() {
            paths.insert(path)
        }

        directoryWatchers = paths.compactMap { path in
            DirectoryWatcher(path: path) { [weak self] in
                Task { @MainActor [weak self] in
                    await self?.watcherTriggered()
                }
            }
        }
        directoryWatchers.forEach { $0.start() }
    }

    private func watcherTriggered() async {
        guard isStarted, isDisplayAwake, !preferences.demoMode else { return }
        await refresh(pipeline: makePipeline())
    }

    func handleIngest(_ event: IngestEvent) {
        guard !preferences.demoMode else { return }
        let now = Date()
        pruneHookSessions(now: now)

        let timestamp = event.timestamp ?? now
        let agent = CollectorParsing.agentKind(from: [
            event.agent,
            event.sessionId,
            event.title
        ])
        let isOrca = [event.agent, event.sessionId, event.projectName, event.targetBundleId]
            .compactMap { $0?.lowercased() }
            .contains { $0.contains("orca") }
        let trimmedSessionID = event.sessionId?.trimmingCharacters(in: .whitespacesAndNewlines)
        let sessionID = trimmedSessionID
            .map { String($0.prefix(128)) }
            .flatMap { $0.isEmpty ? nil : $0 } ?? "default"
        let id = "hook-\(agent.rawValue)-\(sessionID)"
        if let existing = hookSessions[id], timestamp < existing.updatedAt {
            return
        }

        let status = status(for: event)
        let summary = CollectorParsing.sanitizeSummary(event.promptSummary)
        let cwd = event.cwd
        var projectName = event.projectName
            ?? CollectorParsing.projectName(fromPath: cwd)
        if projectName == nil, isOrca {
            projectName = "Orca"
        }
        let existing = hookSessions[id]
        let title = CollectorParsing.sanitizeSummary(event.title)
            ?? summary
            ?? existing?.title
            ?? "\(agent.displayName) session"
        let activeStatuses: [AgentStatus] = [.onIt, .yourTurn, .overToYou]
        let reactivating = (existing?.status == .allSet || existing?.status == .checkIn)
            && activeStatuses.contains(status)
        var startedAt = reactivating ? timestamp : existing?.startedAt ?? timestamp
        if startedAt > timestamp {
            startedAt = timestamp
        }
        let completedAt = status == .allSet || status == .checkIn ? timestamp : nil
        let source: SessionSource
        switch agent {
        case .claude: source = .claudeHook
        case .cursor: source = .cursorHook
        default: source = .customHTTP
        }
        let trimmedBundleID = event.targetBundleId?.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetBundleID = (trimmedBundleID?.isEmpty == false ? trimmedBundleID : nil)
            ?? (isOrca ? AntigravityCollector.orcaBundleID : agent.defaultBundleID)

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
            targetBundleID: targetBundleID,
            workspacePath: cwd
        )
        applyCollection(lastCollection, now: now)
    }

    private func status(for event: IngestEvent) -> AgentStatus {
        if let raw = event.status?.lowercased() {
            switch raw {
            case "on_it", "running", "in_progress", "busy", "working", "active", "started":
                return .onIt
            case "your_turn", "needs_you", "needs-you", "needs_approval", "needs_decision",
                 "waiting_for_user", "waiting_for_approval", "awaiting_user", "decision",
                 "permission", "approval_required", "confirm":
                return .yourTurn
            case "over_to_you", "question", "waiting_for_input", "needs_input", "ask_user",
                 "plan_review":
                return .overToYou
            case "all_set", "complete", "completed", "done", "resolved", "dismissed", "idle",
                 "finished":
                return .allSet
            case "check_in", "failed", "failure", "error", "crashed":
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
        if name.contains("resolved")
            || name.contains("dismissed") {
            return .allSet
        }
        if name.contains("permission")
            || name.contains("approval")
            || name.contains("confirm") {
            return .yourTurn
        }
        if name.contains("needs_you")
            || name.contains("needs-you")
            || name.contains("needs_approval")
            || name.contains("needs_decision")
            || name.contains("waiting_for_user")
            || name.contains("decision") {
            return .yourTurn
        }
        if name.contains("question")
            || name.contains("request_user_input")
            || (name.contains("notification") && detail.contains("question")) {
            return .overToYou
        }
        if name.contains("needs_input")
            || name.contains("waiting_for_input")
            || name.contains("ask_user")
            || name.contains("plan_review") {
            return .overToYou
        }
        if name.contains("stop")
            || name.contains("sessionend")
            || name.contains("session_end")
            || name.contains("complete")
            || name.contains("done")
            || name.contains("finished") {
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
        var byID: [String: AgentSession] = [:]
        var order: [String] = []
        for session in sessions {
            if let existing = byID[session.id] {
                if session.updatedAt >= existing.updatedAt {
                    byID[session.id] = session
                }
            } else {
                order.append(session.id)
                byID[session.id] = session
            }
        }

        var t3ByWorkspace: [WorkspaceKey: [Date]] = [:]
        for session in byID.values where session.source == .t3Code {
            guard let path = CollectorParsing.normalizedWorkspacePath(session.workspacePath) else { continue }
            let key = WorkspaceKey(agent: session.agent, path: path)
            t3ByWorkspace[key, default: []].append(session.updatedAt)
        }

        var hookByConversationID: [String: AgentSession] = [:]
        var antigravityByConversationID: [String: AgentSession] = [:]
        for session in byID.values {
            if session.source == .antigravityLocal,
               let conversationID = Self.antigravityConversationID(session.id) {
                if let existing = antigravityByConversationID[conversationID] {
                    if session.updatedAt >= existing.updatedAt {
                        antigravityByConversationID[conversationID] = session
                    }
                } else {
                    antigravityByConversationID[conversationID] = session
                }
            } else if (session.source == .customHTTP
                || session.source == .claudeHook
                || session.source == .cursorHook),
                let conversationID = Self.hookConversationID(session.id) {
                if let existing = hookByConversationID[conversationID] {
                    if session.updatedAt >= existing.updatedAt {
                        hookByConversationID[conversationID] = session
                    }
                } else {
                    hookByConversationID[conversationID] = session
                }
            }
        }

        return order.compactMap { byID[$0] }.filter { session in
            if session.source == .antigravityLocal,
               let conversationID = Self.antigravityConversationID(session.id),
               let hook = hookByConversationID[conversationID] {
                if Self.prefersHookOverLocal(hook: hook, local: session) {
                    return false
                }
            }
            if (session.source == .customHTTP
                || session.source == .claudeHook
                || session.source == .cursorHook),
               let conversationID = Self.hookConversationID(session.id),
               let local = antigravityByConversationID[conversationID] {
                if !Self.prefersHookOverLocal(hook: session, local: local) {
                    return false
                }
            }
            guard session.source == .codexLocal || session.source == .antigravityLocal,
                  let path = CollectorParsing.normalizedWorkspacePath(session.workspacePath) else {
                return true
            }
            guard let t3Dates = t3ByWorkspace[WorkspaceKey(agent: session.agent, path: path)] else {
                return true
            }
            return !t3Dates.contains { abs($0.timeIntervalSince(session.updatedAt)) <= 10 * 60 }
        }
    }

    private static func prefersHookOverLocal(hook: AgentSession, local: AgentSession) -> Bool {
        if hook.updatedAt >= local.updatedAt {
            return true
        }
        return hook.status.isUrgent && local.status == .onIt
    }

    private static func antigravityConversationID(_ id: String) -> String? {
        let prefix = "antigravity-"
        guard id.hasPrefix(prefix) else { return nil }
        let value = String(id.dropFirst(prefix.count))
        return value.isEmpty ? nil : value
    }

    private static func hookConversationID(_ id: String) -> String? {
        let prefix = "hook-"
        guard id.hasPrefix(prefix) else { return nil }
        let rest = id.dropFirst(prefix.count)
        guard let dash = rest.firstIndex(of: "-") else { return nil }
        let value = String(rest[rest.index(after: dash)...])
        return value.isEmpty ? nil : value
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

    func collect(now: Date, sampleCPU: Bool, previousCPU: Int) async -> CollectionBatch {
        var results = [CollectorResult?](repeating: nil, count: 3)
        await withTaskGroup(of: (Int, CollectorResult).self) { group in
            group.addTask { (0, t3.collect(now: now)) }
            group.addTask { (1, codex.collect(now: now)) }
            group.addTask { (2, antigravity.collect(now: now)) }
            for await (index, result) in group {
                results[index] = result
            }
        }
        let t3Result = results[0] ?? CollectorResult()
        let codexResult = results[1] ?? CollectorResult()
        let antigravityResult = results[2] ?? CollectorResult()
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
            cpuUsagePercent: sampleCPU ? metrics.sampleCPUUsage() : previousCPU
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

private struct WorkspaceKey: Hashable {
    let agent: AgentKind
    let path: String
}

private final class DirectoryWatcher: @unchecked Sendable {
    private let descriptor: Int32
    private let queue = DispatchQueue(label: "com.fizzbox.directory-watcher")
    private let onChange: @Sendable () -> Void
    private let lock = NSLock()
    private var source: DispatchSourceFileSystemObject?
    private var pending: DispatchWorkItem?

    init?(path: String, onChange: @escaping @Sendable () -> Void) {
        let descriptor = open(path, O_EVTONLY)
        guard descriptor >= 0 else { return nil }
        self.descriptor = descriptor
        self.onChange = onChange
    }

    func start() {
        guard source == nil else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .delete, .rename, .extend, .attrib],
            queue: queue
        )
        source.setEventHandler { [weak self] in
            self?.schedule()
        }
        let descriptor = self.descriptor
        source.setCancelHandler {
            close(descriptor)
        }
        self.source = source
        source.resume()
    }

    func stop() {
        lock.lock()
        pending?.cancel()
        pending = nil
        let source = self.source
        self.source = nil
        lock.unlock()
        source?.cancel()
    }

    deinit {
        stop()
    }

    private func schedule() {
        lock.lock()
        pending?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.onChange()
        }
        pending = item
        lock.unlock()
        queue.asyncAfter(deadline: .now() + 0.08, execute: item)
    }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}
