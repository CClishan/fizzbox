import Foundation

public struct CodexCollector: Sendable {
    public let dbPath: String
    private let cache = CacheBox()
    private let rolloutCache = RolloutCache()
    private let connection: PersistentSQLiteConnection

    public init(dbPath: String = CollectorParsing.defaultHomePath(".codex/state_5.sqlite")) {
        self.dbPath = CollectorParsing.expandPath(dbPath)
        self.connection = PersistentSQLiteConnection(path: self.dbPath)
    }

    public func collect(now: Date = Date()) -> CollectorResult {
        let fingerprint = SQLiteDatabaseFingerprint(path: dbPath)
        guard fingerprint.databaseExists else {
            cache.store(nil)
            return CollectorResult()
        }

        let window = DayWindow(containing: now)
        let parsed: ParsedThreads
        if let cached = cache.entry(matching: fingerprint, dayStart: window.start) {
            parsed = cached
        } else {
            parsed = loadThreads(now: now)
            cache.store(
                parsed,
                fingerprint: SQLiteDatabaseFingerprint(path: dbPath),
                dayStart: window.start
            )
        }

        var sessions: [AgentSession] = []
        let recent = parsed.threads
            .filter { now.timeIntervalSince($0.updatedAt) <= 20 * 60 }
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(12)
        let completedToday = parsed.threads
            .filter { window.contains($0.updatedAt) }
            .reduce(0) { count, thread in
                rolloutStatus(path: thread.rolloutPath) == .allSet ? count + 1 : count
            }

        for thread in recent {
            let status = rolloutStatus(path: thread.rolloutPath)
            let cwd = thread.cwd
            let projectName = CollectorParsing.projectName(fromPath: cwd)
            let title = CollectorParsing.sanitizeSummary(thread.title)
                ?? projectName
                ?? "Codex session"
            let completedAt = status == .allSet ? thread.updatedAt : nil
            sessions.append(
                AgentSession(
                    id: "codex-\(thread.id)",
                    agent: .codex,
                    source: .codexLocal,
                    status: status,
                    title: title,
                    projectName: projectName,
                    startedAt: thread.createdAt,
                    updatedAt: thread.updatedAt,
                    completedAt: completedAt,
                    durationSeconds: completedAt.map { max(0, Int($0.timeIntervalSince(thread.createdAt))) },
                    targetBundleID: AgentKind.codex.defaultBundleID,
                    workspacePath: cwd
                )
            )
        }

        return CollectorResult(
            sessions: sessions,
            completedCount: completedToday,
            activeSessionsToday: parsed.activeToday,
            askedYouCount: sessions.filter(\.status.isAskingUser).count
        )
    }

    private func loadThreads(now: Date) -> ParsedThreads {
        let columns = connection.tableColumns("threads")
        guard columns.contains("id") else { return ParsedThreads() }

        let hasCreated = columns.contains("created_at")
        let hasCreatedMS = columns.contains("created_at_ms")
        let hasUpdated = columns.contains("updated_at")
        let hasUpdatedMS = columns.contains("updated_at_ms")
        let hasArchived = columns.contains("archived")

        var selected = ["id", "rollout_path", "cwd", "title"]
        if hasCreated { selected.append("created_at") }
        if hasCreatedMS { selected.append("created_at_ms") }
        if hasUpdated { selected.append("updated_at") }
        if hasUpdatedMS { selected.append("updated_at_ms") }
        let indexes = Dictionary(uniqueKeysWithValues: selected.enumerated().map { ($1, Int32($0)) })

        var sql = "SELECT \(selected.joined(separator: ", ")) FROM threads"
        if hasArchived {
            sql += " WHERE archived = 0"
        }
        if hasUpdated {
            sql += " ORDER BY updated_at DESC"
        } else if hasUpdatedMS {
            sql += " ORDER BY updated_at_ms DESC"
        }

        let window = DayWindow(containing: now)
        var threads: [CodexThread] = []
        var activeToday = 0
        connection.queryEach(sql, row: { row in
            guard let id = row.text(indexes["id"] ?? 0) else { return }
            let createdAt = unixDate(
                seconds: hasCreated ? row.double(indexes["created_at"] ?? 0) : nil,
                milliseconds: hasCreatedMS ? row.double(indexes["created_at_ms"] ?? 0) : nil
            ) ?? now
            let updatedAt = unixDate(
                seconds: hasUpdated ? row.double(indexes["updated_at"] ?? 0) : nil,
                milliseconds: hasUpdatedMS ? row.double(indexes["updated_at_ms"] ?? 0) : nil
            ) ?? createdAt
            let thread = CodexThread(
                id: id,
                rolloutPath: row.text(indexes["rollout_path"] ?? 0),
                cwd: row.text(indexes["cwd"] ?? 0),
                title: row.text(indexes["title"] ?? 0),
                createdAt: createdAt,
                updatedAt: updatedAt
            )
            threads.append(thread)
            if window.contains(updatedAt) {
                activeToday += 1
            }
        })

        return ParsedThreads(
            threads: threads,
            activeToday: activeToday
        )
    }

    private func unixDate(seconds: Double?, milliseconds: Double?) -> Date? {
        if let seconds, seconds > 0 {
            return Date(timeIntervalSince1970: seconds > 1e10 ? seconds / 1_000 : seconds)
        }
        if let milliseconds, milliseconds > 0 {
            return Date(timeIntervalSince1970: milliseconds / 1_000)
        }
        return nil
    }

    private func rolloutStatus(path: String?) -> AgentStatus {
        guard let path else { return .onIt }
        let stamp = SQLiteFileStamp(path: path)
        guard stamp.exists else { return .onIt }
        let key = RolloutKey(path: path, stamp: stamp)
        if let cached = rolloutCache.value(for: key) {
            return cached
        }
        let status = readRolloutStatus(path: path, stamp: stamp)
        rolloutCache.store(status, for: key)
        return status
    }

    private func readRolloutStatus(path: String, stamp: SQLiteFileStamp) -> AgentStatus {
        guard let handle = try? FileHandle(forReadingFrom: URL(fileURLWithPath: path)) else {
            return .onIt
        }
        defer { try? handle.close() }

        let maxBytes = 12 * 1_024
        let size = UInt64(max(0, stamp.size))
        let offset = size > UInt64(maxBytes) ? size - UInt64(maxBytes) : 0
        guard (try? handle.seek(toOffset: offset)) != nil,
              let data = try? handle.read(upToCount: maxBytes),
              !data.isEmpty else {
            return .onIt
        }

        var lines = String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline)
        if offset > 0, !lines.isEmpty {
            lines.removeFirst()
        }

        let markers = [
            "approval", "permission", "waiting_for_user", "request_user_input",
            "task_failed", "turn_failed", "response_failed",
            "task_complete", "turn_complete", "response_completed", "agent_turn_complete",
            "task_started", "turn_started", "function_call", "reasoning", "agent_message"
        ]

        for line in lines.reversed() {
            let lowered = line.lowercased()
            guard markers.contains(where: { lowered.contains($0) }) else { continue }
            guard let lineData = line.data(using: .utf8),
                  let object = (try? JSONSerialization.jsonObject(with: lineData)) as? [String: Any] else {
                continue
            }
            let marker = typeMarkers(in: object).joined(separator: " ").lowercased()
            guard !marker.isEmpty else { continue }

            if marker.contains("approval")
                || marker.contains("permission")
                || marker.contains("waiting_for_user") {
                return .yourTurn
            }
            if marker.contains("request_user_input") {
                return .overToYou
            }
            if marker.contains("task_failed")
                || marker.contains("turn_failed")
                || marker.contains("response_failed") {
                return .checkIn
            }
            if marker.contains("task_complete")
                || marker.contains("turn_complete")
                || marker.contains("response_completed")
                || marker.contains("agent_turn_complete") {
                return .allSet
            }
            if marker.contains("task_started")
                || marker.contains("turn_started")
                || marker.contains("function_call")
                || marker.contains("reasoning")
                || marker.contains("agent_message") {
                return .onIt
            }
        }
        return .onIt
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
}

private struct CodexThread: Sendable {
    var id: String
    var rolloutPath: String?
    var cwd: String?
    var title: String?
    var createdAt: Date
    var updatedAt: Date
}

private struct ParsedThreads: Sendable {
    var threads: [CodexThread] = []
    var activeToday: Int = 0
}

private struct RolloutKey: Hashable, Sendable {
    var path: String
    var stamp: SQLiteFileStamp
}

private final class RolloutCache: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [RolloutKey: AgentStatus] = [:]

    func value(for key: RolloutKey) -> AgentStatus? {
        lock.lock()
        defer { lock.unlock() }
        return values[key]
    }

    func store(_ status: AgentStatus, for key: RolloutKey) {
        lock.lock()
        if values.count > 2_048 {
            values.removeAll(keepingCapacity: true)
        }
        values[key] = status
        lock.unlock()
    }
}

private final class CacheBox: @unchecked Sendable {
    private let lock = NSLock()
    private var parsed: ParsedThreads?
    private var fingerprint: SQLiteDatabaseFingerprint?
    private var dayStart: TimeInterval?

    func entry(matching fingerprint: SQLiteDatabaseFingerprint, dayStart: TimeInterval) -> ParsedThreads? {
        lock.lock()
        defer { lock.unlock() }
        guard let parsed,
              self.fingerprint == fingerprint,
              self.dayStart == dayStart else {
            return nil
        }
        return parsed
    }

    func store(
        _ parsed: ParsedThreads?,
        fingerprint newFingerprint: SQLiteDatabaseFingerprint? = nil,
        dayStart: TimeInterval = 0
    ) {
        lock.lock()
        self.parsed = parsed
        fingerprint = parsed == nil ? nil : newFingerprint
        self.dayStart = parsed == nil ? nil : dayStart
        lock.unlock()
    }
}
