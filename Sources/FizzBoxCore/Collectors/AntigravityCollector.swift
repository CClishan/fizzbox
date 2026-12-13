import Foundation

public struct AntigravityCollector: Sendable {
    public let dbPath: String
    private let cache = CacheBox()
    private let connection: PersistentSQLiteConnection

    public init(
        dbPath: String = CollectorParsing.defaultHomePath(".gemini/antigravity/conversation_summaries.db")
    ) {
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
        if let cached = cache.entry(matching: fingerprint, dayStart: window.start) {
            return cached.result(at: now)
        }

        let columns = connection.tableColumns("conversation_summaries")
        guard columns.contains("conversation_id") else {
            let empty = CachedCollection(dayStart: window.start)
            cache.store(empty, fingerprint: SQLiteDatabaseFingerprint(path: dbPath))
            return empty.result(at: now)
        }

        let createdColumn: String?
        if columns.contains("created_time") {
            createdColumn = "created_time"
        } else if columns.contains("created_at") {
            createdColumn = "created_at"
        } else {
            createdColumn = nil
        }

        var selected = [
            "conversation_id",
            "title",
            "status",
            "not_fully_idle",
            "last_modified_time",
            "workspace_uris"
        ]
        if let createdColumn {
            selected.append(createdColumn)
        }
        let indexes = Dictionary(uniqueKeysWithValues: selected.enumerated().map { ($1, Int32($0)) })
        var sql = "SELECT \(selected.joined(separator: ", ")) FROM conversation_summaries"
        if columns.contains("killed") {
            sql += " WHERE killed = 0"
        }
        sql += " ORDER BY last_modified_time DESC"

        var sessions: [CachedSession] = []
        var activeToday = 0
        var completedToday = 0
        connection.queryEach(sql, row: { row in
            guard let id = row.text(indexes["conversation_id"] ?? 0) else { return }
            let modifiedAt = self.date(from: row, index: indexes["last_modified_time"] ?? 0, fallback: now)
            let statusValue = row.text(indexes["status"] ?? 0) ?? ""
            let notFullyIdle = row.int(indexes["not_fully_idle"] ?? 0) ?? 0
            let busy = notFullyIdle != 0
                || (!statusValue.isEmpty && statusValue != "CASCADE_RUN_STATUS_IDLE")

            if window.contains(modifiedAt) {
                activeToday += 1
                if !busy {
                    completedToday += 1
                }
            }

            let status: AgentStatus
            let expiry: Date?
            if busy {
                status = .onIt
                expiry = nil
            } else {
                let age = now.timeIntervalSince(modifiedAt)
                guard age >= -300, age <= 10 * 60 else { return }
                status = .allSet
                expiry = modifiedAt
            }

            let workspace = self.workspacePath(from: row.text(indexes["workspace_uris"] ?? 0))
            let projectName = CollectorParsing.projectName(fromPath: workspace)
            let title = CollectorParsing.sanitizeSummary(row.text(indexes["title"] ?? 0))
                ?? projectName
                ?? "Antigravity conversation"

            var startedAt = modifiedAt
            var durationSeconds: Int?
            if let createdColumn,
               let index = indexes[createdColumn],
               let created = self.optionalDate(from: row, index: index),
               created <= modifiedAt {
                    startedAt = created
                    durationSeconds = max(0, Int(modifiedAt.timeIntervalSince(created)))
            }
            sessions.append(
                CachedSession(
                    session: AgentSession(
                        id: "antigravity-\(id)",
                        agent: .antigravity,
                        source: .antigravityLocal,
                        status: status,
                        title: title,
                        projectName: projectName,
                        startedAt: startedAt,
                        updatedAt: modifiedAt,
                        completedAt: status == .allSet ? modifiedAt : nil,
                        durationSeconds: durationSeconds,
                        targetBundleID: AgentKind.antigravity.defaultBundleID,
                        workspacePath: workspace
                    ),
                    expiration: expiry?.timeIntervalSince1970
                )
            )
        })

        let collection = CachedCollection(
            dayStart: window.start,
            sessions: sessions,
            completedCount: completedToday,
            activeSessionsToday: activeToday
        )
        cache.store(collection, fingerprint: SQLiteDatabaseFingerprint(path: dbPath))
        return collection.result(at: now)
    }

    private func date(from row: SQLiteRowReader, index: Int32, fallback: Date) -> Date {
        optionalDate(from: row, index: index) ?? fallback
    }

    private func optionalDate(from row: SQLiteRowReader, index: Int32) -> Date? {
        if let text = row.text(index),
           let parsed = CollectorParsing.date(from: text) {
            return parsed
        }
        if let number = row.double(index),
           let parsed = CollectorParsing.date(fromUnixNumber: number) {
            return parsed
        }
        return nil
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
        let lowered = raw.lowercased()
        if lowered.hasPrefix("file://") {
            var path = String(raw.dropFirst("file://".count))
            if !path.hasPrefix("/") {
                path = "/" + path
            }
            return path.removingPercentEncoding ?? path
        }
        return raw
    }
}

private struct CachedSession: Sendable {
    let session: AgentSession
    let expiration: TimeInterval?

    func resolved(at now: Date) -> AgentSession? {
        guard let expiration else { return session }
        let age = now.timeIntervalSince1970 - expiration
        guard age >= -300, age <= 10 * 60 else { return nil }
        return session
    }
}

private struct CachedCollection: Sendable {
    let dayStart: TimeInterval
    var sessions: [CachedSession] = []
    var completedCount: Int = 0
    var activeSessionsToday: Int = 0

    func result(at now: Date) -> CollectorResult {
        CollectorResult(
            sessions: sessions.compactMap { $0.resolved(at: now) },
            completedCount: completedCount,
            activeSessionsToday: activeSessionsToday,
            askedYouCount: 0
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
