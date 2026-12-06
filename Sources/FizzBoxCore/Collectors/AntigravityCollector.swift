import Foundation

public struct AntigravityCollector: Sendable {
    public let dbPath: String

    public init(
        dbPath: String = CollectorParsing.defaultHomePath(".gemini/antigravity/conversation_summaries.db")
    ) {
        self.dbPath = CollectorParsing.expandPath(dbPath)
    }

    public func collect(now: Date = Date()) -> CollectorResult {
        let reader = SQLiteReader(path: dbPath)
        guard reader.fileExists else { return CollectorResult() }

        let rows = reader.query(
            """
            SELECT conversation_id, title, status, not_fully_idle, last_modified_time, workspace_uris
            FROM conversation_summaries
            WHERE killed = 0
            ORDER BY last_modified_time DESC
            LIMIT 10
            """
        )

        var sessions: [AgentSession] = []
        var activeToday = 0
        var completedToday = 0

        for row in rows {
            guard let id = row.string("conversation_id") else { continue }
            let modifiedAt = CollectorParsing.date(from: row.string("last_modified_time"))
                ?? CollectorParsing.date(fromUnixNumber: row.double("last_modified_time") ?? 0)
                ?? now
            let statusValue = row.string("status") ?? ""
            let notFullyIdle = row.int("not_fully_idle") ?? 0
            let busy = notFullyIdle != 0
                || (!statusValue.isEmpty && statusValue != "CASCADE_RUN_STATUS_IDLE")
            let status: AgentStatus

            if busy {
                status = .onIt
            } else if now.timeIntervalSince(modifiedAt) <= 10 * 60 {
                status = .allSet
            } else {
                if CollectorParsing.isToday(modifiedAt, now: now) {
                    activeToday += 1
                    if statusValue == "CASCADE_RUN_STATUS_IDLE" {
                        completedToday += 1
                    }
                }
                continue
            }

            if CollectorParsing.isToday(modifiedAt, now: now) {
                activeToday += 1
                if status == .allSet {
                    completedToday += 1
                }
            }

            let workspace = workspacePath(from: row.string("workspace_uris"))
            let projectName = CollectorParsing.projectName(fromPath: workspace)
            let title = CollectorParsing.sanitizeSummary(row.string("title"))
                ?? projectName
                ?? "Antigravity conversation"
            let completedAt = status == .allSet ? modifiedAt : nil

            sessions.append(
                AgentSession(
                    id: "antigravity-\(id)",
                    agent: .antigravity,
                    source: .antigravityLocal,
                    status: status,
                    title: title,
                    projectName: projectName,
                    startedAt: modifiedAt.addingTimeInterval(-30 * 60),
                    updatedAt: modifiedAt,
                    completedAt: completedAt,
                    durationSeconds: 30 * 60,
                    targetBundleID: AgentKind.antigravity.defaultBundleID,
                    workspacePath: workspace
                )
            )
        }

        return CollectorResult(
            sessions: sessions,
            completedCount: completedToday,
            activeSessionsToday: activeToday,
            askedYouCount: 0
        )
    }

    private func workspacePath(from raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }

        if let data = raw.data(using: .utf8),
           let values = (try? JSONSerialization.jsonObject(with: data)) as? [String],
           let first = values.first {
            return filePath(from: first)
        }

        let first = raw
            .split(separator: ",")
            .first
            .map(String.init)?
            .trimmingCharacters(in: CharacterSet(charactersIn: " \t\r\n[]\""))
        return first.flatMap(filePath(from:))
    }

    private func filePath(from raw: String) -> String? {
        guard !raw.isEmpty else { return nil }
        if let url = URL(string: raw), url.isFileURL {
            return url.path
        }
        return raw
    }
}
