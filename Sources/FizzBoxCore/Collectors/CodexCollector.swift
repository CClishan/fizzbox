import Foundation

public struct CodexCollector: Sendable {
    public let dbPath: String

    public init(dbPath: String = CollectorParsing.defaultHomePath(".codex/state_5.sqlite")) {
        self.dbPath = CollectorParsing.expandPath(dbPath)
    }

    public func collect(now: Date = Date()) -> CollectorResult {
        let reader = SQLiteReader(path: dbPath)
        guard reader.fileExists else { return CollectorResult() }

        let rows = reader.query(
            """
            SELECT id, rollout_path, created_at, updated_at, created_at_ms, updated_at_ms,
                   cwd, title, model_provider
            FROM threads
            WHERE archived = 0
            ORDER BY updated_at DESC
            LIMIT 12
            """
        )

        var sessions: [AgentSession] = []
        var activeToday = 0
        var completedToday = 0

        for row in rows {
            guard let id = row.string("id") else { continue }
            let createdAt = unixDate(row.double("created_at"), fallbackMilliseconds: row.double("created_at_ms"))
                ?? now
            let updatedAt = unixDate(row.double("updated_at"), fallbackMilliseconds: row.double("updated_at_ms"))
                ?? createdAt

            if CollectorParsing.isToday(updatedAt, now: now) {
                activeToday += 1
            }

            guard now.timeIntervalSince(updatedAt) <= 20 * 60 else { continue }

            let rolloutPath = row.string("rollout_path")
            let status = rolloutStatus(path: rolloutPath)
            if status == .allSet, CollectorParsing.isToday(updatedAt, now: now) {
                completedToday += 1
            }

            let cwd = row.string("cwd")
            let projectName = CollectorParsing.projectName(fromPath: cwd)
            let title = CollectorParsing.sanitizeSummary(row.string("title"))
                ?? projectName
                ?? "Codex session"
            let completedAt = status == .allSet ? updatedAt : nil

            sessions.append(
                AgentSession(
                    id: "codex-\(id)",
                    agent: .codex,
                    source: .codexLocal,
                    status: status,
                    title: title,
                    projectName: projectName,
                    startedAt: createdAt,
                    updatedAt: updatedAt,
                    completedAt: completedAt,
                    durationSeconds: completedAt.map { max(0, Int($0.timeIntervalSince(createdAt))) },
                    targetBundleID: AgentKind.codex.defaultBundleID,
                    workspacePath: cwd
                )
            )
        }

        return CollectorResult(
            sessions: sessions,
            completedCount: completedToday,
            activeSessionsToday: activeToday,
            askedYouCount: sessions.filter(\.status.isAskingUser).count
        )
    }

    private func unixDate(_ seconds: Double?, fallbackMilliseconds: Double?) -> Date? {
        if let seconds, seconds > 0 {
            return Date(timeIntervalSince1970: seconds)
        }
        if let fallbackMilliseconds, fallbackMilliseconds > 0 {
            return Date(timeIntervalSince1970: fallbackMilliseconds / 1_000)
        }
        return nil
    }

    private func rolloutStatus(path: String?) -> AgentStatus {
        guard let path,
              let tail = readTail(path: path, maxBytes: 12 * 1_024),
              !tail.isEmpty else {
            return .onIt
        }

        var inferred: AgentStatus = .onIt
        for line in tail.split(whereSeparator: \.isNewline) {
            guard let data = line.data(using: .utf8),
                  let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                continue
            }
            let marker = typeMarkers(in: object).joined(separator: " ").lowercased()
            guard !marker.isEmpty else { continue }

            if marker.contains("approval")
                || marker.contains("permission")
                || marker.contains("request_user_input")
                || marker.contains("waiting_for_user") {
                inferred = .yourTurn
            } else if marker.contains("task_complete")
                || marker.contains("turn_complete")
                || marker.contains("response_completed")
                || marker.contains("agent_turn_complete") {
                inferred = .allSet
            } else if marker.contains("task_started")
                || marker.contains("turn_started")
                || marker.contains("function_call")
                || marker.contains("reasoning")
                || marker.contains("agent_message") {
                inferred = .onIt
            }
        }
        return inferred
    }

    private func typeMarkers(in object: [String: Any], depth: Int = 3) -> [String] {
        let keys = ["type", "event", "event_type", "name", "status", "kind"]
        var markers: [String] = []
        for (key, value) in object {
            let lowered = key.lowercased()
            if keys.contains(lowered), let string = value as? String {
                markers.append(string)
            }
            guard depth > 0 else { continue }
            if let nested = value as? [String: Any] {
                markers.append(contentsOf: typeMarkers(in: nested, depth: depth - 1))
            } else if let array = value as? [Any] {
                for item in array {
                    if let nested = item as? [String: Any] {
                        markers.append(contentsOf: typeMarkers(in: nested, depth: depth - 1))
                    }
                }
            }
        }
        return markers
    }

    private func readTail(path: String, maxBytes: Int) -> String? {
        guard FileManager.default.fileExists(atPath: path),
              let handle = try? FileHandle(forReadingFrom: URL(fileURLWithPath: path)) else {
            return nil
        }
        defer { try? handle.close() }

        guard let size = try? handle.seekToEnd() else { return nil }
        let offset = size > UInt64(maxBytes) ? size - UInt64(maxBytes) : 0
        guard (try? handle.seek(toOffset: offset)) != nil,
              let data = try? handle.read(upToCount: maxBytes),
              !data.isEmpty else {
            return nil
        }

        var text = String(decoding: data, as: UTF8.self)
        if offset > 0, let firstNewline = text.firstIndex(of: "\n") {
            text = String(text[text.index(after: firstNewline)...])
        }
        return text
    }
}
