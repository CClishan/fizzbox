import Foundation

public struct T3CodeCollector: Sendable {
    public let dbPath: String

    public init(dbPath: String = CollectorParsing.defaultHomePath(".t3/userdata/statev2.sqlite")) {
        self.dbPath = CollectorParsing.expandPath(dbPath)
    }

    public func collect(now: Date = Date()) -> CollectorResult {
        let reader = SQLiteReader(path: dbPath)
        guard reader.fileExists else { return CollectorResult() }

        let projectRows = reader.query(
            "SELECT project_id, title, workspace_root FROM projection_projects"
        )
        var projects: [String: T3Project] = [:]
        for row in projectRows {
            guard let id = row.string("project_id") else { continue }
            projects[id] = T3Project(
                title: row.string("title"),
                workspaceRoot: row.string("workspace_root")
            )
        }

        let threadRows = reader.query(
            """
            SELECT thread_id, project_id, title, default_provider, provider_instance_id,
                   created_at, updated_at, archived_at, deleted_at, payload_json
            FROM orchestration_v2_projection_threads
            WHERE deleted_at IS NULL AND archived_at IS NULL
            ORDER BY updated_at DESC
            """
        )
        let threads: [T3Thread] = threadRows.compactMap { row in
            guard let id = row.string("thread_id") else { return nil }
            let payload = CollectorParsing.jsonObject(
                from: row.string("payload_json").flatMap { $0.data(using: .utf8) }
            )
            return T3Thread(
                id: id,
                projectID: row.string("project_id"),
                title: row.string("title") ?? CollectorParsing.string(in: payload ?? [:], keys: ["title"]),
                defaultProvider: row.string("default_provider"),
                providerInstanceID: row.string("provider_instance_id"),
                createdAt: CollectorParsing.date(from: row.string("created_at")) ?? now,
                updatedAt: CollectorParsing.date(from: row.string("updated_at")) ?? now
            )
        }
        var threadsByID: [String: T3Thread] = [:]
        for thread in threads {
            threadsByID[thread.id] = thread
        }

        let runRows = reader.query(
            """
            SELECT run_id, thread_id, ordinal, provider, provider_instance_id, status,
                   requested_at, completed_at, payload_json
            FROM orchestration_v2_projection_runs
            ORDER BY thread_id ASC, ordinal DESC
            """
        )
        var allRuns: [T3Run] = []
        var latestRunByThread: [String: T3Run] = [:]
        for row in runRows {
            guard let runID = row.string("run_id"),
                  let threadID = row.string("thread_id") else { continue }
            let payload = CollectorParsing.jsonObject(
                from: row.string("payload_json").flatMap { $0.data(using: .utf8) }
            )
            let run = T3Run(
                id: runID,
                threadID: threadID,
                ordinal: row.int("ordinal") ?? 0,
                provider: row.string("provider"),
                providerInstanceID: row.string("provider_instance_id"),
                status: (CollectorParsing.string(in: payload ?? [:], keys: ["status"]) ?? row.string("status") ?? "")
                    .lowercased(),
                startedAt: CollectorParsing.date(from: payload?["startedAt"])
                    ?? CollectorParsing.date(from: row.string("requested_at")),
                completedAt: CollectorParsing.date(from: payload?["completedAt"])
                    ?? CollectorParsing.date(from: row.string("completed_at")),
                promptSummary: CollectorParsing.sanitizeSummary(
                    CollectorParsing.string(
                        in: payload ?? [:],
                        keys: ["title", "message", "error", "prompt", "command", "toolName", "tool_name", "kind"]
                    )
                )
            )
            allRuns.append(run)
            if latestRunByThread[threadID] == nil {
                latestRunByThread[threadID] = run
            }
        }

        let runtimeRows = reader.query(
            """
            SELECT runtime_request_id, thread_id, node_id, provider_turn_id, kind, status,
                   created_at, resolved_at, payload_json
            FROM orchestration_v2_projection_runtime_requests
            ORDER BY created_at DESC
            """
        )
        var requests: [T3RuntimeRequest] = []
        var openRequestByThread: [String: T3RuntimeRequest] = [:]
        for row in runtimeRows {
            guard let id = row.string("runtime_request_id") else { continue }
            let payload = CollectorParsing.jsonObject(
                from: row.string("payload_json").flatMap { $0.data(using: .utf8) }
            )
            let kind = row.string("kind") ?? ""
            let resolvedAt = CollectorParsing.date(from: row.string("resolved_at"))
            let request = T3RuntimeRequest(
                id: id,
                threadID: row.string("thread_id"),
                kind: kind,
                status: runtimeStatus(for: kind),
                createdAt: CollectorParsing.date(from: row.string("created_at")) ?? now,
                resolvedAt: resolvedAt,
                promptSummary: promptSummary(from: payload, fallbackKind: kind)
            )
            requests.append(request)
            guard resolvedAt == nil,
                  let threadID = request.threadID,
                  let requestStatus = request.status else { continue }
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

        let subagentRows = reader.query(
            """
            SELECT subagent_id, thread_id, run_id, parent_node_id, provider, driver,
                   provider_instance_id, child_thread_id, status, started_at, completed_at,
                   updated_at, payload_json
            FROM orchestration_v2_projection_subagents
            ORDER BY started_at DESC
            """
        )
        let subagents: [T3Subagent] = subagentRows.compactMap { row in
            guard let id = row.string("subagent_id"),
                  let threadID = row.string("thread_id") else { return nil }
            let payload = CollectorParsing.jsonObject(
                from: row.string("payload_json").flatMap { $0.data(using: .utf8) }
            )
            return T3Subagent(
                id: id,
                threadID: threadID,
                childThreadID: row.string("child_thread_id"),
                provider: row.string("provider"),
                driver: row.string("driver"),
                providerInstanceID: row.string("provider_instance_id"),
                status: (row.string("status") ?? "").lowercased(),
                startedAt: CollectorParsing.date(from: row.string("started_at"))
                    ?? CollectorParsing.date(from: payload?["startedAt"]),
                completedAt: CollectorParsing.date(from: row.string("completed_at"))
                    ?? CollectorParsing.date(from: payload?["completedAt"]),
                updatedAt: CollectorParsing.date(from: row.string("updated_at")),
                title: CollectorParsing.sanitizeSummary(
                    CollectorParsing.string(in: payload ?? [:], keys: ["title"], maxDepth: 1)
                )
            )
        }.filter { threadsByID[$0.threadID] != nil }
        let childThreadIDs = Set(subagents.compactMap(\.childThreadID))
        let activeSubagents = Dictionary(grouping: subagents.filter { subagent in
            subagent.isRunning && subagent.childThreadID.flatMap { openRequestByThread[$0] } == nil
        }, by: \.threadID)

        var sessions: [AgentSession] = []
        for thread in threads where !childThreadIDs.contains(thread.id) {
            let run = latestRunByThread[thread.id]
            let openRequest = openRequestByThread[thread.id]
            let runningChildren = activeSubagents[thread.id] ?? []
            guard openRequest != nil || run != nil else { continue }

            let status: AgentStatus
            let startedAt: Date
            let updatedAt: Date
            let completedAt: Date?
            let durationSeconds: Int?
            let promptSummary: String?

            if let openRequest, let requestStatus = openRequest.status {
                status = requestStatus
                startedAt = run?.startedAt ?? thread.createdAt
                updatedAt = max(openRequest.createdAt, run?.startedAt ?? thread.updatedAt)
                completedAt = nil
                durationSeconds = nil
                promptSummary = openRequest.promptSummary
            } else if !runningChildren.isEmpty,
                      let run, !run.status.contains("fail"), !run.status.contains("interrupt") {
                status = .teamWork
                startedAt = run.startedAt ?? thread.createdAt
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

                if run.status.contains("run") || run.status.contains("start") || run.status.contains("pend") {
                    status = .onIt
                    startedAt = runStarted
                    updatedAt = max(runStarted, thread.updatedAt)
                    completedAt = nil
                    durationSeconds = nil
                    promptSummary = nil
                } else if run.status.contains("fail") {
                    guard age <= 15 * 60 else { continue }
                    status = .checkIn
                    startedAt = runStarted
                    updatedAt = referenceDate
                    completedAt = runCompleted ?? referenceDate
                    durationSeconds = max(0, Int(referenceDate.timeIntervalSince(runStarted)))
                    promptSummary = runPromptSummary(run)
                } else if run.status.contains("complete") || run.status.contains("interrupt") {
                    guard age <= 15 * 60 else { continue }
                    status = .allSet
                    startedAt = runStarted
                    updatedAt = referenceDate
                    completedAt = runCompleted ?? referenceDate
                    durationSeconds = max(0, Int(referenceDate.timeIntervalSince(runStarted)))
                    promptSummary = nil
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
            sessions.append(
                AgentSession(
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
            )
        }

        for subagent in subagents {
            let openRequest = subagent.childThreadID.flatMap { openRequestByThread[$0] }
            let status: AgentStatus
            let referenceDate: Date

            if let openRequest, let requestStatus = openRequest.status {
                status = requestStatus
                referenceDate = openRequest.createdAt
            } else if subagent.isRunning {
                status = .onIt
                referenceDate = subagent.updatedAt ?? subagent.startedAt ?? now
            } else if subagent.status.contains("fail") {
                let date = subagent.completedAt ?? subagent.updatedAt ?? subagent.startedAt ?? now
                guard now.timeIntervalSince(date) <= 10 * 60 else { continue }
                status = .checkIn
                referenceDate = date
            } else if subagent.status.contains("complete") {
                let date = subagent.completedAt ?? subagent.updatedAt ?? subagent.startedAt ?? now
                guard now.timeIntervalSince(date) <= 10 * 60 else { continue }
                status = .allSet
                referenceDate = date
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

            sessions.append(
                AgentSession(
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
            )
        }

        let activeThreadIDsToday = Set(
            allRuns.compactMap { run -> String? in
                let date = run.completedAt ?? run.startedAt
                guard let date, CollectorParsing.isToday(date, now: now) else { return nil }
                return run.threadID
            }
        )
        let completedCount = allRuns.filter { run in
            guard (run.status.contains("complete") || run.status.contains("interrupt")),
                  let completedAt = run.completedAt else { return false }
            return CollectorParsing.isToday(completedAt, now: now)
        }.count
        let askedYouCount = requests.filter { request in
            guard request.status != nil,
                  let threadID = request.threadID,
                  threadsByID[threadID] != nil else { return false }
            return request.resolvedAt == nil || CollectorParsing.isToday(request.createdAt, now: now)
        }.count

        return CollectorResult(
            sessions: sessions,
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

    private func runPromptSummary(_ run: T3Run) -> String? {
        run.promptSummary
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
        completedAt == nil && ["running", "starting", "started"].contains(status)
    }
}
