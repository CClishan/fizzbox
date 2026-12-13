import Foundation

public struct T3CodeCollector: Sendable {
    public let dbPath: String
    private let cache = CacheBox()
    private let connection: ConnectionBox

    public init(dbPath: String = CollectorParsing.defaultHomePath(".t3/userdata/statev2.sqlite")) {
        self.dbPath = CollectorParsing.expandPath(dbPath)
        self.connection = ConnectionBox(path: self.dbPath)
    }

    public func collect(now: Date = Date()) -> CollectorResult {
        let fingerprint = SQLiteDatabaseFingerprint(path: dbPath)
        guard fingerprint.databaseExists else {
            cache.store(nil)
            return CollectorResult()
        }

        let window = DayWindow(containing: now)
        if let cached = cache.entry(matching: fingerprint, dayStart: window.start) {
            return cached.result(at: now)
        }

        let cached = build(connection: connection.value, window: window, now: now)
        cache.store(cached, fingerprint: SQLiteDatabaseFingerprint(path: dbPath))
        return cached.result(at: now)
    }

    static func isRunningStatus(_ value: String) -> Bool {
        let padded = normalizedStatus(value)
        return padded.contains(" running ")
            || padded.contains(" started ")
            || padded.contains(" starting ")
            || padded.contains(" pending ")
            || padded.contains(" queued ")
            || padded.contains(" requested ")
            || padded.contains(" in progress ")
            || padded.contains(" active ")
    }

    static func isFailedStatus(_ value: String) -> Bool {
        let padded = normalizedStatus(value)
        return padded.contains(" failed ")
            || padded.contains(" fail ")
            || padded.contains(" failure ")
            || padded.contains(" error ")
            || padded.contains(" errored ")
            || padded.contains(" crashed ")
    }

    static func isCompletedStatus(_ value: String) -> Bool {
        let padded = normalizedStatus(value)
        return padded.contains(" complete ")
            || padded.contains(" completed ")
            || padded.contains(" success ")
            || padded.contains(" succeeded ")
            || padded.contains(" interrupted ")
            || padded.contains(" interrupt ")
            || padded.contains(" cancelled ")
            || padded.contains(" canceled ")
            || padded.contains(" done ")
            || padded.contains(" finished ")
    }

    static func isInterruptedStatus(_ value: String) -> Bool {
        let padded = normalizedStatus(value)
        return padded.contains(" interrupted ")
            || padded.contains(" interrupt ")
            || padded.contains(" cancelled ")
            || padded.contains(" canceled ")
    }

    private static func normalizedStatus(_ value: String) -> String {
        let separators = CharacterSet(charactersIn: "_-/.")
        let normalized = value.lowercased().unicodeScalars.map { scalar -> Character in
            separators.contains(scalar) ? " " : Character(String(scalar))
        }
        return " " + String(normalized).split(whereSeparator: \.isWhitespace).joined(separator: " ") + " "
    }

    private func build(
        connection: PersistentSQLiteConnection,
        window: DayWindow,
        now: Date
    ) -> CachedCollection {
        let dayStart = window.start
        var projects: [String: T3Project] = [:]
        connection.queryEach(
            "SELECT project_id, title, workspace_root FROM projection_projects",
            row: { row in
                guard let id = row.text(0) else { return }
                projects[id] = T3Project(title: row.text(1), workspaceRoot: row.text(2))
            }
        )

        var threadsByID: [String: T3Thread] = [:]
        connection.queryEach(
            """
            SELECT thread_id, project_id, title, default_provider, provider_instance_id,
                   created_at, updated_at, payload_json
            FROM orchestration_v2_projection_threads
            WHERE deleted_at IS NULL AND archived_at IS NULL
            ORDER BY updated_at DESC
            """,
            row: { row in
                guard let id = row.text(0) else { return }
                var title = row.text(2)
                var payload: [String: Any]?
                if title == nil || title?.isEmpty == true {
                    payload = CollectorParsing.jsonObject(from: row.text(7).flatMap { $0.data(using: .utf8) })
                    title = CollectorParsing.string(in: payload ?? [:], keys: ["title"])
                }
                threadsByID[id] = T3Thread(
                    id: id,
                    projectID: row.text(1),
                    title: title,
                    defaultProvider: row.text(3),
                    providerInstanceID: row.text(4),
                    createdAt: CollectorParsing.date(from: row.text(5)) ?? now,
                    updatedAt: CollectorParsing.date(from: row.text(6)) ?? now
                )
            }
        )

        var latestRuns: [String: T3Run] = [:]
        connection.queryEach(
            """
            SELECT run_id, thread_id, ordinal, provider, provider_instance_id, status,
                   requested_at, completed_at, payload_json
            FROM (
                SELECT run_id, thread_id, ordinal, provider, provider_instance_id, status,
                       requested_at, completed_at, payload_json,
                       ROW_NUMBER() OVER (PARTITION BY thread_id ORDER BY ordinal DESC) AS fizzbox_rank
                FROM orchestration_v2_projection_runs
            )
            WHERE fizzbox_rank = 1
            """,
            row: { row in
                guard let id = row.text(0), let threadID = row.text(1) else { return }
                var status = row.text(5) ?? ""
                var started = CollectorParsing.date(from: row.text(6))
                var completed = CollectorParsing.date(from: row.text(7))
                var payload: [String: Any]?
                if status.isEmpty || started == nil || completed == nil || Self.isFailedStatus(status) {
                    payload = CollectorParsing.jsonObject(from: row.text(8).flatMap { $0.data(using: .utf8) })
                    if status.isEmpty {
                        status = CollectorParsing.string(in: payload ?? [:], keys: ["status"]) ?? ""
                    }
                    if started == nil {
                        started = CollectorParsing.date(from: payload?["startedAt"])
                    }
                    if completed == nil {
                        completed = CollectorParsing.date(from: payload?["completedAt"])
                    }
                }
                latestRuns[threadID] = T3Run(
                    id: id,
                    threadID: threadID,
                    ordinal: row.int(2) ?? 0,
                    provider: row.text(3),
                    providerInstanceID: row.text(4),
                    status: status.lowercased(),
                    startedAt: started,
                    completedAt: completed,
                    promptSummary: CollectorParsing.sanitizeSummary(
                        CollectorParsing.string(
                            in: payload ?? [:],
                            keys: ["title", "message", "error", "prompt", "command", "toolName", "tool_name", "kind"]
                        )
                    )
                )
            }
        )

        var openRequestByThread: [String: T3RuntimeRequest] = [:]
        var askedYouCount = 0
        let cutoff = CollectorParsing.iso8601String(from: dayStart - 86_400)
        connection.queryEach(
            """
            SELECT runtime_request_id, thread_id, kind, created_at, resolved_at, payload_json
            FROM orchestration_v2_projection_runtime_requests
            WHERE resolved_at IS NULL OR created_at >= ?
            ORDER BY created_at DESC
            """,
            bindings: [.text(cutoff)],
            row: { row in
                guard let id = row.text(0) else { return }
                let kind = row.text(2) ?? ""
                let createdAt = CollectorParsing.date(from: row.text(3)) ?? now
                let resolvedAt = CollectorParsing.date(from: row.text(4))
                let requestStatus = self.runtimeStatus(for: kind)
                let threadID = row.text(1)

                if let threadID,
                   threadsByID[threadID] != nil,
                   requestStatus != nil,
                   resolvedAt == nil || window.contains(createdAt) {
                    askedYouCount += 1
                }

                guard resolvedAt == nil,
                      let threadID,
                      let requestStatus else {
                    return
                }
                let payload = CollectorParsing.jsonObject(
                    from: row.text(5).flatMap { $0.data(using: .utf8) }
                )
                let request = T3RuntimeRequest(
                    id: id,
                    threadID: threadID,
                    kind: kind,
                    status: requestStatus,
                    createdAt: createdAt,
                    resolvedAt: nil,
                    promptSummary: self.promptSummary(from: payload, fallbackKind: kind)
                )
                if let current = openRequestByThread[threadID] {
                    if request.createdAt > current.createdAt
                        || (request.createdAt == current.createdAt
                            && requestStatus.priority > (current.status?.priority ?? 0)) {
                        openRequestByThread[threadID] = request
                    }
                } else {
                    openRequestByThread[threadID] = request
                }
            }
        )

        var childThreadIDs: Set<String> = []
        connection.queryEach(
            """
            SELECT thread_id, child_thread_id
            FROM orchestration_v2_projection_subagents
            WHERE child_thread_id IS NOT NULL
            """,
            row: { row in
                guard let threadID = row.text(0),
                      let childID = row.text(1),
                      threadsByID[threadID] != nil else {
                    return
                }
                childThreadIDs.insert(childID)
            }
        )

        var subagents: [T3Subagent] = []
        connection.queryEach(
            """
            SELECT subagent_id, thread_id, child_thread_id, provider, driver,
                   provider_instance_id, status, started_at, completed_at, updated_at, payload_json
            FROM orchestration_v2_projection_subagents
            WHERE completed_at IS NULL OR completed_at >= ? OR updated_at >= ? OR started_at >= ?
            ORDER BY started_at DESC
            """,
            bindings: [.text(cutoff), .text(cutoff), .text(cutoff)],
            row: { row in
                guard let id = row.text(0),
                      let threadID = row.text(1),
                      threadsByID[threadID] != nil else {
                    return
                }
                let payload = CollectorParsing.jsonObject(
                    from: row.text(10).flatMap { $0.data(using: .utf8) }
                )
                subagents.append(
                    T3Subagent(
                        id: id,
                        threadID: threadID,
                        childThreadID: row.text(2),
                        provider: row.text(3),
                        driver: row.text(4),
                        providerInstanceID: row.text(5),
                        status: (row.text(6) ?? "").lowercased(),
                        startedAt: CollectorParsing.date(from: row.text(7))
                            ?? CollectorParsing.date(from: payload?["startedAt"]),
                        completedAt: CollectorParsing.date(from: row.text(8))
                            ?? CollectorParsing.date(from: payload?["completedAt"]),
                        updatedAt: CollectorParsing.date(from: row.text(9)),
                        title: CollectorParsing.sanitizeSummary(
                            CollectorParsing.string(in: payload ?? [:], keys: ["title"], maxDepth: 1)
                        )
                    )
                )
            }
        )

        let activeSubagents = Dictionary(grouping: subagents.filter { subagent in
            subagent.isRunning && subagent.childThreadID.flatMap { openRequestByThread[$0] } == nil
        }, by: \.threadID)

        var cachedSessions: [CachedSession] = []
        let orderedThreads = threadsByID.values.sorted { $0.updatedAt > $1.updatedAt }
        for thread in orderedThreads where !childThreadIDs.contains(thread.id) {
            let run = latestRuns[thread.id]
            let openRequest = openRequestByThread[thread.id]
            let runningChildren = activeSubagents[thread.id] ?? []
            guard openRequest != nil || run != nil || !runningChildren.isEmpty else { continue }

            let status: AgentStatus
            let startedAt: Date
            let updatedAt: Date
            let completedAt: Date?
            let durationSeconds: Int?
            let promptSummary: String?
            var expiry: Date?

            let parentFailed = run.map { Self.isFailedStatus($0.status) } ?? false
            let parentInterrupted = run.map { Self.isInterruptedStatus($0.status) } ?? false

            if let openRequest, let requestStatus = openRequest.status {
                status = requestStatus
                startedAt = run?.startedAt ?? thread.createdAt
                updatedAt = max(openRequest.createdAt, run?.startedAt ?? thread.updatedAt)
                completedAt = nil
                durationSeconds = nil
                promptSummary = openRequest.promptSummary
            } else if !runningChildren.isEmpty, !parentFailed, !parentInterrupted {
                status = .teamWork
                let childStart = runningChildren.compactMap(\.startedAt).min()
                startedAt = run?.startedAt ?? childStart ?? thread.createdAt
                let latestChildUpdate = runningChildren.compactMap { $0.updatedAt ?? $0.startedAt }.max()
                updatedAt = max(startedAt, thread.updatedAt, latestChildUpdate ?? startedAt)
                completedAt = nil
                durationSeconds = nil
                promptSummary = nil
            } else if let run {
                let runStarted = run.startedAt ?? thread.updatedAt
                let runCompleted = run.completedAt
                let referenceDate = runCompleted ?? runStarted
                let age = now.timeIntervalSince(referenceDate)

                if Self.isRunningStatus(run.status) {
                    status = .onIt
                    startedAt = runStarted
                    updatedAt = max(runStarted, thread.updatedAt)
                    completedAt = nil
                    durationSeconds = nil
                    promptSummary = nil
                } else if Self.isFailedStatus(run.status) {
                    guard age >= -300, age <= 15 * 60 else { continue }
                    status = .checkIn
                    startedAt = runStarted
                    updatedAt = referenceDate
                    completedAt = runCompleted ?? referenceDate
                    durationSeconds = max(0, Int(referenceDate.timeIntervalSince(runStarted)))
                    promptSummary = run.promptSummary
                    expiry = referenceDate
                } else if Self.isCompletedStatus(run.status) {
                    guard age >= -300, age <= 15 * 60 else { continue }
                    status = .allSet
                    startedAt = runStarted
                    updatedAt = referenceDate
                    completedAt = runCompleted ?? referenceDate
                    durationSeconds = max(0, Int(referenceDate.timeIntervalSince(runStarted)))
                    promptSummary = nil
                    expiry = referenceDate
                } else {
                    continue
                }
            } else {
                continue
            }

            let project = thread.projectID.flatMap { projects[$0] }
            let agent = CollectorParsing.agentKind(from: [
                run?.provider,
                run?.providerInstanceID,
                thread.defaultProvider,
                thread.providerInstanceID
            ])
            let session = AgentSession(
                id: "t3-thread-\(thread.id)",
                agent: agent,
                source: .t3Code,
                status: status,
                title: CollectorParsing.sanitizeSummary(thread.title ?? project?.title, maxLength: 80)
                    ?? project?.title
                    ?? "T3 session",
                projectName: project?.title,
                promptSummary: promptSummary,
                startedAt: startedAt,
                updatedAt: updatedAt,
                completedAt: completedAt,
                durationSeconds: durationSeconds,
                orchestratedByT3: true,
                isSubagent: thread.id.hasPrefix("thread:delegated-task:"),
                activeSubagentCount: status == .teamWork ? runningChildren.count : nil,
                targetBundleID: AgentKind.t3.defaultBundleID,
                workspacePath: project?.workspaceRoot
            )
            cachedSessions.append(
                CachedSession(
                    session: session,
                    expiration: expiry?.timeIntervalSince1970,
                    window: expiry == nil ? nil : 15 * 60
                )
            )
        }

        for subagent in subagents {
            let openRequest = subagent.childThreadID.flatMap { openRequestByThread[$0] }
            let status: AgentStatus
            let referenceDate: Date
            var expiry: Date?

            if let openRequest, let requestStatus = openRequest.status {
                status = requestStatus
                referenceDate = openRequest.createdAt
            } else if subagent.isRunning {
                status = .onIt
                referenceDate = subagent.updatedAt ?? subagent.startedAt ?? now
            } else if Self.isFailedStatus(subagent.status) {
                let date = subagent.completedAt ?? subagent.updatedAt ?? subagent.startedAt ?? now
                let age = now.timeIntervalSince(date)
                guard age >= -300, age <= 10 * 60 else { continue }
                status = .checkIn
                referenceDate = date
                expiry = date
            } else if Self.isCompletedStatus(subagent.status) {
                let date = subagent.completedAt ?? subagent.updatedAt ?? subagent.startedAt ?? now
                let age = now.timeIntervalSince(date)
                guard age >= -300, age <= 10 * 60 else { continue }
                status = .allSet
                referenceDate = date
                expiry = date
            } else {
                continue
            }

            let thread = threadsByID[subagent.threadID]
            let project = thread?.projectID.flatMap { projects[$0] }
            let startedAt = subagent.startedAt ?? thread?.createdAt ?? referenceDate
            let completedAt = status == .checkIn || status == .allSet ? referenceDate : nil
            let durationSeconds = completedAt.map { max(0, Int($0.timeIntervalSince(startedAt))) }
            let provider = subagent.provider ?? subagent.driver ?? "T3"
            let title = subagent.title ?? "\(provider) subagent"

            let session = AgentSession(
                id: "t3-subagent-\(subagent.id)",
                agent: CollectorParsing.agentKind(from: [
                    subagent.provider,
                    subagent.driver,
                    subagent.providerInstanceID
                ]),
                source: .t3Code,
                status: status,
                title: title,
                projectName: project?.title,
                promptSummary: openRequest?.promptSummary,
                startedAt: startedAt,
                updatedAt: referenceDate,
                completedAt: completedAt,
                durationSeconds: durationSeconds,
                orchestratedByT3: true,
                isSubagent: true,
                targetBundleID: AgentKind.t3.defaultBundleID,
                workspacePath: project?.workspaceRoot
            )
            cachedSessions.append(
                CachedSession(
                    session: session,
                    expiration: expiry?.timeIntervalSince1970,
                    window: expiry == nil ? nil : 10 * 60
                )
            )
        }

        let scanStart = CollectorParsing.iso8601String(from: dayStart - 86_400)
        let scanEnd = CollectorParsing.iso8601String(from: dayStart + 2 * 86_400)
        var activeThreadIDsToday: Set<String> = []
        var completedCount = 0
        connection.queryEach(
            """
            SELECT thread_id, status, requested_at, completed_at, payload_json
            FROM orchestration_v2_projection_runs
            WHERE completed_at IS NULL OR requested_at IS NULL
               OR (completed_at >= ? AND completed_at < ?)
               OR (requested_at >= ? AND requested_at < ?)
            """,
            bindings: [.text(scanStart), .text(scanEnd), .text(scanStart), .text(scanEnd)],
            row: { row in
                var status = row.text(1) ?? ""
                var requested = CollectorParsing.date(from: row.text(2))
                var completed = CollectorParsing.date(from: row.text(3))
                if status.isEmpty || requested == nil || completed == nil {
                    let payload = CollectorParsing.jsonObject(
                        from: row.text(4).flatMap { $0.data(using: .utf8) }
                    )
                    if status.isEmpty {
                        status = CollectorParsing.string(in: payload ?? [:], keys: ["status"]) ?? ""
                    }
                    if requested == nil, row.isNull(2) {
                        requested = CollectorParsing.date(from: payload?["startedAt"])
                    }
                    if completed == nil, row.isNull(3) {
                        completed = CollectorParsing.date(from: payload?["completedAt"])
                    }
                }
                guard let threadID = row.text(0),
                      let date = completed ?? requested,
                      window.contains(date) else {
                    return
                }
                activeThreadIDsToday.insert(threadID)
                if Self.isCompletedStatus(status), let completed, window.contains(completed) {
                    completedCount += 1
                }
            }
        )

        return CachedCollection(
            dayStart: dayStart,
            sessions: cachedSessions,
            completedCount: completedCount,
            activeSessionsToday: activeThreadIDsToday.count,
            askedYouCount: askedYouCount
        )
    }

    private func runtimeStatus(for kind: String) -> AgentStatus? {
        let lowered = kind.lowercased()
        if lowered.contains("approval")
            || lowered.contains("permission")
            || lowered.contains("confirm") {
            return .yourTurn
        }
        if lowered.contains("question")
            || lowered.contains("input")
            || lowered.contains("plan") {
            return .overToYou
        }
        return nil
    }

    private func promptSummary(from payload: [String: Any]?, fallbackKind: String) -> String? {
        guard let payload else {
            return CollectorParsing.sanitizeSummary(fallbackKind)
        }
        let raw = CollectorParsing.string(
            in: payload,
            keys: ["title", "question", "prompt", "message", "command", "toolName", "tool_name", "kind"]
        )
        return CollectorParsing.sanitizeSummary(raw) ?? CollectorParsing.sanitizeSummary(fallbackKind)
    }
}

private struct T3Project: Sendable {
    var title: String?
    var workspaceRoot: String?
}

private struct T3Thread: Sendable {
    var id: String
    var projectID: String?
    var title: String?
    var defaultProvider: String?
    var providerInstanceID: String?
    var createdAt: Date
    var updatedAt: Date
}

private struct T3Run: Sendable {
    var id: String
    var threadID: String
    var ordinal: Int64
    var provider: String?
    var providerInstanceID: String?
    var status: String
    var startedAt: Date?
    var completedAt: Date?
    var promptSummary: String?
}

private struct T3RuntimeRequest: Sendable {
    var id: String
    var threadID: String?
    var kind: String
    var status: AgentStatus?
    var createdAt: Date
    var resolvedAt: Date?
    var promptSummary: String?
}

private struct T3Subagent: Sendable {
    var id: String
    var threadID: String
    var childThreadID: String?
    var provider: String?
    var driver: String?
    var providerInstanceID: String?
    var status: String
    var startedAt: Date?
    var completedAt: Date?
    var updatedAt: Date?
    var title: String?

    var isRunning: Bool {
        completedAt == nil && T3CodeCollector.isRunningStatus(status)
    }
}

private struct CachedSession: Sendable {
    let session: AgentSession
    let expiration: TimeInterval?
    let window: TimeInterval?

    func resolved(at now: Date) -> AgentSession? {
        guard let expiration, let window else { return session }
        let age = now.timeIntervalSince1970 - expiration
        guard age >= -300, age <= window else { return nil }
        return session
    }
}

private struct CachedCollection: Sendable {
    let dayStart: TimeInterval
    let sessions: [CachedSession]
    let completedCount: Int
    let activeSessionsToday: Int
    let askedYouCount: Int

    func result(at now: Date) -> CollectorResult {
        CollectorResult(
            sessions: sessions.compactMap { $0.resolved(at: now) },
            completedCount: completedCount,
            activeSessionsToday: activeSessionsToday,
            askedYouCount: askedYouCount
        )
    }
}

private final class CacheBox: @unchecked Sendable {
    private let lock = NSLock()
    private var cached: CachedCollection?
    private var fingerprint: SQLiteDatabaseFingerprint?

    func entry(matching fingerprint: SQLiteDatabaseFingerprint, dayStart: TimeInterval) -> CachedCollection? {
        lock.lock()
        defer { lock.unlock() }
        guard let cached, self.fingerprint == fingerprint, cached.dayStart == dayStart else {
            return nil
        }
        return cached
    }

    func store(_ collection: CachedCollection?, fingerprint newFingerprint: SQLiteDatabaseFingerprint? = nil) {
        lock.lock()
        cached = collection
        fingerprint = collection == nil ? nil : newFingerprint
        lock.unlock()
    }
}

private final class ConnectionBox: @unchecked Sendable {
    let value: PersistentSQLiteConnection

    init(path: String) {
        value = PersistentSQLiteConnection(path: path)
    }
}
