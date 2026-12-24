import Foundation

public struct AntigravityCollector: Sendable {
    public static let defaultPrimaryDBPath = CollectorParsing.defaultHomePath(
        ".gemini/antigravity/conversation_summaries.db"
    )
    public static let defaultAdditionalDBPaths = [
        CollectorParsing.defaultHomePath(".gemini/antigravity-cli/conversation_summaries.db")
    ]
    public static let defaultSessionDirectories = [
        CollectorParsing.defaultHomePath("Library/Application Support/orca/agy-sessions"),
        CollectorParsing.defaultHomePath("Library/Application Support/Orca/agy-sessions"),
        CollectorParsing.defaultHomePath(".orca/agy-sessions"),
        CollectorParsing.defaultHomePath(".config/orca/agy-sessions")
    ]
    public static let orcaBundleID = "com.stablyai.orca"

    public let dbPath: String
    public let additionalDBPaths: [String]
    public let sessionDirectories: [String]
    private let pool = DatabasePool()

    public init() {
        self.init(
            dbPath: Self.defaultPrimaryDBPath,
            additionalDBPaths: Self.defaultAdditionalDBPaths,
            sessionDirectories: Self.defaultSessionDirectories
        )
    }

    public init(
        dbPath: String,
        additionalDBPaths: [String] = [],
        sessionDirectories: [String] = []
    ) {
        self.dbPath = CollectorParsing.expandPath(dbPath)
        self.additionalDBPaths = additionalDBPaths.map(CollectorParsing.expandPath)
        self.sessionDirectories = sessionDirectories.map(CollectorParsing.expandPath)
    }

    public func collect(now: Date = Date()) -> CollectorResult {
        let discovered = Self.discoverDatabases(
            primaryDBPath: dbPath,
            additionalDBPaths: additionalDBPaths,
            sessionDirectories: sessionDirectories
        )
        pool.prune(keeping: Set(discovered.map(\.path)))

        let window = DayWindow(containing: now)
        var mergedSessions: [String: CachedSession] = [:]
        var activeIDs: Set<String> = []
        var completedIDs: Set<String> = []
        var askedIDs: Set<String> = []

        for database in discovered {
            let collection = pool.collect(
                database: database,
                now: now,
                window: window
            )
            activeIDs.formUnion(collection.activeIDs)
            completedIDs.formUnion(collection.completedIDs)
            askedIDs.formUnion(collection.askedIDs)
            for cached in collection.sessions {
                let id = cached.session.id
                if let existing = mergedSessions[id] {
                    mergedSessions[id] = Self.preferredSession(existing, cached)
                } else {
                    mergedSessions[id] = cached
                }
            }
        }

        var resolvedSessions: [AgentSession] = []
        var activeConversationIDs: Set<String> = []
        for cached in mergedSessions.values {
            guard let session = cached.resolved(at: now) else { continue }
            resolvedSessions.append(session)
            if session.status.isActiveWork,
               session.id.hasPrefix("antigravity-") {
                activeConversationIDs.insert(String(session.id.dropFirst("antigravity-".count)))
            }
        }
        completedIDs.subtract(askedIDs)
        completedIDs.subtract(activeConversationIDs)

        return CollectorResult(
            sessions: resolvedSessions,
            completedCount: completedIDs.count,
            activeSessionsToday: activeIDs.count,
            askedYouCount: askedIDs.count
        )
    }

    public func watchPaths() -> [String] {
        var paths: [String] = []
        var seen: Set<String> = []

        func append(_ path: String) {
            let expanded = CollectorParsing.expandPath(path)
            guard seen.insert(expanded).inserted else { return }
            paths.append(expanded)
        }

        func appendDatabase(_ path: String) {
            append(URL(fileURLWithPath: path).deletingLastPathComponent().path)
            if FileManager.default.fileExists(atPath: path) {
                append(path)
            }
            let wal = path + "-wal"
            if FileManager.default.fileExists(atPath: wal) {
                append(wal)
            }
        }

        appendDatabase(dbPath)
        for path in additionalDBPaths {
            appendDatabase(path)
        }
        for directory in sessionDirectories {
            if FileManager.default.fileExists(atPath: directory) {
                append(directory)
            } else {
                let parent = URL(fileURLWithPath: directory).deletingLastPathComponent().path
                if FileManager.default.fileExists(atPath: parent) {
                    append(parent)
                }
            }
        }

        let discovered = Self.discoverDatabases(
            primaryDBPath: dbPath,
            additionalDBPaths: additionalDBPaths,
            sessionDirectories: sessionDirectories
        )
        for database in discovered {
            append(database.path)
            let wal = database.path + "-wal"
            if FileManager.default.fileExists(atPath: wal) {
                append(wal)
            }
        }
        return paths
    }

    static func discoverDefaultDatabases() -> [DiscoveredDatabase] {
        discoverDatabases(
            primaryDBPath: defaultPrimaryDBPath,
            additionalDBPaths: defaultAdditionalDBPaths,
            sessionDirectories: defaultSessionDirectories
        )
    }

    static func discoverDatabases(
        primaryDBPath: String?,
        additionalDBPaths: [String],
        sessionDirectories: [String]
    ) -> [DiscoveredDatabase] {
        var discovered: [DiscoveredDatabase] = []
        var indexByIdentity: [String: Int] = [:]

        func consider(_ rawPath: String, isOrcaSession: Bool) {
            let path = CollectorParsing.expandPath(rawPath)
            guard FileManager.default.fileExists(atPath: path) else { return }
            let resolved = resolvedPath(path)
            let orca = isOrcaSession || resolved.contains("/agy-sessions/")
            let identity = fileIdentity(path)
            if let index = indexByIdentity[identity] {
                if orca, !discovered[index].isOrcaSession {
                    discovered[index] = DiscoveredDatabase(
                        path: discovered[index].path,
                        isOrcaSession: true
                    )
                }
                return
            }
            indexByIdentity[identity] = discovered.count
            discovered.append(DiscoveredDatabase(path: path, isOrcaSession: orca))
        }

        if let primaryDBPath {
            consider(primaryDBPath, isOrcaSession: false)
        }
        for path in additionalDBPaths {
            consider(path, isOrcaSession: false)
        }
        for directory in sessionDirectories {
            let expanded = CollectorParsing.expandPath(directory)
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: expanded, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                continue
            }
            for path in conversationDatabases(in: expanded, remainingDepth: 2) {
                consider(path, isOrcaSession: true)
            }
        }
        return discovered
    }

    private static func preferredSession(_ lhs: CachedSession, _ rhs: CachedSession) -> CachedSession {
        if lhs.session.updatedAt != rhs.session.updatedAt {
            return lhs.session.updatedAt > rhs.session.updatedAt ? lhs : rhs
        }
        if lhs.session.status.priority != rhs.session.status.priority {
            return lhs.session.status.priority > rhs.session.status.priority ? lhs : rhs
        }
        return lhs
    }

    private static func conversationDatabases(in directory: String, remainingDepth: Int) -> [String] {
        var found: [String] = []
        let database = (directory as NSString).appendingPathComponent("conversation_summaries.db")
        if FileManager.default.fileExists(atPath: database) {
            found.append(database)
        }
        guard remainingDepth > 0,
              let children = try? FileManager.default.contentsOfDirectory(atPath: directory) else {
            return found
        }
        for child in children.sorted() {
            if child.hasPrefix(".") || Self.skippedSessionSubdirectories.contains(child) {
                continue
            }
            let childPath = (directory as NSString).appendingPathComponent(child)
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: childPath, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                continue
            }
            found.append(
                contentsOf: conversationDatabases(in: childPath, remainingDepth: remainingDepth - 1)
            )
        }
        return found
    }

    private static func fileIdentity(_ path: String) -> String {
        let stamp = SQLiteFileStamp(path: path)
        if stamp.exists {
            return "\(stamp.device):\(stamp.inode)"
        }
        return resolvedPath(path)
    }

    private static func resolvedPath(_ path: String) -> String {
        URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
    }

    fileprivate static func readDatabase(
        connection: PersistentSQLiteConnection,
        isOrcaSession: Bool,
        now: Date,
        window: DayWindow
    ) -> CachedCollection {
        let columns = connection.tableColumns("conversation_summaries")
        guard columns.contains("conversation_id") else {
            return CachedCollection(dayStart: window.start)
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
        if columns.contains("agent_name") {
            selected.append("agent_name")
        }
        if columns.contains("preview") {
            selected.append("preview")
        }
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
        var activeIDs: Set<String> = []
        var completedIDs: Set<String> = []
        var askedIDs: Set<String> = []
        connection.queryEach(sql, row: { row in
            guard let id = row.text(indexes["conversation_id"] ?? 0) else { return }
            let modifiedAt = date(from: row, index: indexes["last_modified_time"] ?? 0, fallback: now)
            let statusValue = row.text(indexes["status"] ?? 0) ?? ""
            let notFullyIdle = row.int(indexes["not_fully_idle"] ?? 0) ?? 0
            let preview = indexes["preview"].flatMap { row.text($0) }
            let agentName = indexes["agent_name"].flatMap { row.text($0) }
            let classification = classify(
                statusValue: statusValue,
                notFullyIdle: notFullyIdle,
                modifiedAt: modifiedAt,
                now: now
            )

            if window.contains(modifiedAt) {
                activeIDs.insert(id)
                if classification.countsAsCompleted {
                    completedIDs.insert(id)
                }
            }
            if classification.countsAsAsked {
                askedIDs.insert(id)
            }

            guard let status = classification.status else { return }

            let workspace = workspacePath(from: row.text(indexes["workspace_uris"] ?? 0))
            let sanitizedAgent = CollectorParsing.sanitizeSummary(agentName)
            let projectName: String?
            if let fromWorkspace = CollectorParsing.projectName(fromPath: workspace) {
                projectName = fromWorkspace
            } else if let sanitizedAgent {
                projectName = sanitizedAgent
            } else if isOrcaSession {
                projectName = "Orca"
            } else {
                projectName = nil
            }
            let title = CollectorParsing.sanitizeSummary(row.text(indexes["title"] ?? 0))
                ?? sanitizedAgent
                ?? projectName
                ?? "Antigravity conversation"

            var startedAt = modifiedAt
            var durationSeconds: Int?
            if let createdColumn,
               let index = indexes[createdColumn],
               let created = optionalDate(from: row, index: index),
               created <= modifiedAt {
                startedAt = created
                durationSeconds = max(0, Int(modifiedAt.timeIntervalSince(created)))
            }

            let promptSummary: String?
            switch status {
            case .yourTurn, .overToYou, .checkIn:
                promptSummary = CollectorParsing.sanitizeSummary(preview)
            default:
                promptSummary = nil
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
                        promptSummary: promptSummary,
                        startedAt: startedAt,
                        updatedAt: modifiedAt,
                        completedAt: (status == .allSet || status == .checkIn) ? modifiedAt : nil,
                        durationSeconds: durationSeconds,
                        targetBundleID: isOrcaSession
                            ? Self.orcaBundleID
                            : AgentKind.antigravity.defaultBundleID,
                        workspacePath: workspace
                    ),
                    expiration: classification.expiration?.timeIntervalSince1970
                )
            )
        })

        return CachedCollection(
            dayStart: window.start,
            sessions: sessions,
            activeIDs: activeIDs,
            completedIDs: completedIDs,
            askedIDs: askedIDs
        )
    }

    private static func classify(
        statusValue: String,
        notFullyIdle: Int64,
        modifiedAt: Date,
        now: Date
    ) -> Classification {
        let upperStatus = statusValue.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let age = now.timeIntervalSince(modifiedAt)
        let recent = age >= -300 && age <= 10 * 60

        if containsAny(upperStatus, Self.needsYouTokens) {
            return Classification(status: .yourTurn, expiration: nil, countsAsCompleted: false, countsAsAsked: true)
        }
        if containsAny(upperStatus, Self.questionTokens) {
            return Classification(status: .overToYou, expiration: nil, countsAsCompleted: false, countsAsAsked: true)
        }
        if containsAny(upperStatus, Self.errorTokens) {
            guard recent else {
                return Classification(status: nil, expiration: nil, countsAsCompleted: false, countsAsAsked: false)
            }
            return Classification(
                status: .checkIn,
                expiration: modifiedAt,
                countsAsCompleted: false,
                countsAsAsked: false
            )
        }

        let idle = notFullyIdle == 0
            && (upperStatus.isEmpty || Self.idleStatuses.contains(upperStatus))
        if idle {
            guard recent else {
                return Classification(status: nil, expiration: nil, countsAsCompleted: true, countsAsAsked: false)
            }
            return Classification(
                status: .allSet,
                expiration: modifiedAt,
                countsAsCompleted: true,
                countsAsAsked: false
            )
        }

        return Classification(status: .onIt, expiration: nil, countsAsCompleted: false, countsAsAsked: false)
    }

    private static let idleStatuses: Set<String> = [
        "CASCADE_RUN_STATUS_IDLE",
        "CASCADE_RUN_STATUS_COMPLETED",
        "CASCADE_RUN_STATUS_DONE",
        "IDLE",
        "COMPLETED",
        "COMPLETE",
        "DONE"
    ]

    private static let skippedSessionSubdirectories: Set<String> = [
        "annotations",
        "bin",
        "brain",
        "builtin",
        "cache",
        "conversations",
        "crashes",
        "daemon",
        "implicit",
        "knowledge",
        "lib",
        "log",
        "mcp",
        "media_cas",
        "persistent_terminals",
        "plugin_bin",
        "plugin_cli_shims",
        "plugin_data",
        "presence",
        "scratch",
        "sidecar_data",
        "worktrees"
    ]

    private static let needsYouTokens = [
        "NEEDS_YOU",
        "NEEDS_APPROVAL",
        "NEEDS_DECISION",
        "WAITING_FOR_USER",
        "WAITING_FOR_APPROVAL",
        "AWAITING_USER",
        "AWAITING_APPROVAL",
        "PENDING_APPROVAL",
        "APPROVAL",
        "PERMISSION",
        "CONFIRM"
    ]

    private static let questionTokens = [
        "QUESTION",
        "USER_INPUT",
        "ASK_USER",
        "WAITING_INPUT",
        "WAITING_FOR_INPUT",
        "NEEDS_INPUT",
        "PLAN_REVIEW"
    ]

    private static let errorTokens = [
        "FAILED",
        "FAILURE",
        "ERROR",
        "CRASHED"
    ]

    private static func containsAny(_ value: String, _ tokens: [String]) -> Bool {
        tokens.contains { value.contains($0) }
    }

    private static func date(from row: SQLiteRowReader, index: Int32, fallback: Date) -> Date {
        optionalDate(from: row, index: index) ?? fallback
    }

    private static func optionalDate(from row: SQLiteRowReader, index: Int32) -> Date? {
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

    private static func workspacePath(from raw: String?) -> String? {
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

    private static func filePath(from raw: String) -> String? {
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

struct DiscoveredDatabase: Sendable, Equatable {
    let path: String
    let isOrcaSession: Bool
}

private struct Classification {
    let status: AgentStatus?
    let expiration: Date?
    let countsAsCompleted: Bool
    let countsAsAsked: Bool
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
    var activeIDs: Set<String> = []
    var completedIDs: Set<String> = []
    var askedIDs: Set<String> = []
}

private final class DatabasePool: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [String: PoolEntry] = [:]

    func prune(keeping paths: Set<String>) {
        lock.lock()
        defer { lock.unlock() }
        entries = entries.filter { path, _ in
            paths.contains(path) && FileManager.default.fileExists(atPath: path)
        }
    }

    func collect(
        database: DiscoveredDatabase,
        now: Date,
        window: DayWindow
    ) -> CachedCollection {
        lock.lock()
        defer { lock.unlock() }

        let fingerprint = SQLiteDatabaseFingerprint(path: database.path)
        guard fingerprint.databaseExists else {
            entries.removeValue(forKey: database.path)
            return CachedCollection(dayStart: window.start)
        }

        let entry: PoolEntry
        if let existing = entries[database.path] {
            entry = existing
        } else {
            entry = PoolEntry(connection: PersistentSQLiteConnection(path: database.path))
            entries[database.path] = entry
        }

        if let cached = entry.cached,
           entry.fingerprint == fingerprint,
           cached.dayStart == window.start,
           entry.isOrcaSession == database.isOrcaSession {
            return cached
        }

        let collection = AntigravityCollector.readDatabase(
            connection: entry.connection,
            isOrcaSession: database.isOrcaSession,
            now: now,
            window: window
        )
        entry.cached = collection
        entry.fingerprint = SQLiteDatabaseFingerprint(path: database.path)
        entry.isOrcaSession = database.isOrcaSession
        entries[database.path] = entry
        return collection
    }
}

private final class PoolEntry: @unchecked Sendable {
    let connection: PersistentSQLiteConnection
    var cached: CachedCollection?
    var fingerprint: SQLiteDatabaseFingerprint?
    var isOrcaSession: Bool = false

    init(connection: PersistentSQLiteConnection) {
        self.connection = connection
    }
}
