import Darwin
import Foundation
import SQLite3

public enum SQLiteValue: Sendable, Equatable {
    case null
    case integer(Int64)
    case real(Double)
    case text(String)

    public var stringValue: String? {
        switch self {
        case .text(let value): return value
        case .integer(let value): return String(value)
        case .real(let value): return String(value)
        case .null: return nil
        }
    }

    public var intValue: Int64? {
        switch self {
        case .integer(let value): return value
        case .real(let value): return Int64(value)
        case .text(let value): return Int64(value)
        case .null: return nil
        }
    }

    public var doubleValue: Double? {
        switch self {
        case .integer(let value): return Double(value)
        case .real(let value): return value
        case .text(let value): return Double(value)
        case .null: return nil
        }
    }
}

public enum SQLiteBinding: Sendable {
    case integer(Int64)
    case real(Double)
    case text(String)
    case null
}

public struct SQLiteRow: Sendable {
    private let storage: [String: SQLiteValue]

    init(storage: [String: SQLiteValue]) {
        self.storage = storage
    }

    public subscript(column: String) -> SQLiteValue {
        storage[column] ?? .null
    }

    public func string(_ column: String) -> String? {
        self[column].stringValue
    }

    public func int(_ column: String) -> Int64? {
        self[column].intValue
    }

    public func double(_ column: String) -> Double? {
        self[column].doubleValue
    }

    public func rawValue(_ column: String) -> Any? {
        switch self[column] {
        case .null: return nil
        case .integer(let value): return value
        case .real(let value): return value
        case .text(let value): return value
        }
    }
}

public struct SQLiteReader: Sendable {
    public let path: String

    public init(path: String) {
        self.path = CollectorParsing.expandPath(path)
    }

    public var fileExists: Bool {
        FileManager.default.fileExists(atPath: path)
    }

    public func query(_ sql: String, bindings: [SQLiteBinding] = []) -> [SQLiteRow] {
        guard fileExists else { return [] }

        var database: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        guard sqlite3_open_v2(path, &database, flags, nil) == SQLITE_OK,
              let database else {
            sqlite3_close(database)
            return []
        }
        defer { sqlite3_close(database) }

        sqlite3_busy_timeout(database, 1_000)

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK,
              let statement else {
            sqlite3_finalize(statement)
            return []
        }
        defer { sqlite3_finalize(statement) }

        for (offset, binding) in bindings.enumerated() {
            let index = Int32(offset + 1)
            switch binding {
            case .integer(let value):
                sqlite3_bind_int64(statement, index, value)
            case .real(let value):
                sqlite3_bind_double(statement, index, value)
            case .text(let value):
                let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                _ = value.withCString {
                    sqlite3_bind_text(statement, index, $0, -1, transient)
                }
            case .null:
                sqlite3_bind_null(statement, index)
            }
        }

        var rows: [SQLiteRow] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            var values: [String: SQLiteValue] = [:]
            for column in 0..<sqlite3_column_count(statement) {
                guard let namePointer = sqlite3_column_name(statement, column) else { continue }
                let name = String(cString: namePointer)
                values[name] = value(statement: statement, column: column)
            }
            rows.append(SQLiteRow(storage: values))
        }
        return rows
    }

    private func value(statement: OpaquePointer, column: Int32) -> SQLiteValue {
        switch sqlite3_column_type(statement, column) {
        case SQLITE_INTEGER:
            return .integer(sqlite3_column_int64(statement, column))
        case SQLITE_FLOAT:
            return .real(sqlite3_column_double(statement, column))
        case SQLITE_TEXT:
            guard let pointer = sqlite3_column_text(statement, column) else {
                return .null
            }
            let count = Int(sqlite3_column_bytes(statement, column))
            let buffer = UnsafeRawBufferPointer(start: pointer, count: count)
            return .text(String(decoding: buffer, as: UTF8.self))
        default:
            return .null
        }
    }
}

struct SQLiteFileStamp: Equatable, Hashable, Sendable {
    var exists: Bool
    var device: UInt64
    var inode: UInt64
    var size: Int64
    var modifiedSeconds: Int64
    var modifiedNanoseconds: Int64

    init(
        exists: Bool,
        device: UInt64,
        inode: UInt64,
        size: Int64,
        modifiedSeconds: Int64,
        modifiedNanoseconds: Int64
    ) {
        self.exists = exists
        self.device = device
        self.inode = inode
        self.size = size
        self.modifiedSeconds = modifiedSeconds
        self.modifiedNanoseconds = modifiedNanoseconds
    }

    static let missing = SQLiteFileStamp(
        exists: false,
        device: 0,
        inode: 0,
        size: 0,
        modifiedSeconds: 0,
        modifiedNanoseconds: 0
    )

    init(path: String) {
        var info = stat()
        guard path.withCString({ stat($0, &info) }) == 0 else {
            self = .missing
            return
        }
        exists = true
        device = UInt64(info.st_dev)
        inode = UInt64(info.st_ino)
        size = Int64(info.st_size)
        modifiedSeconds = Int64(info.st_mtimespec.tv_sec)
        modifiedNanoseconds = Int64(info.st_mtimespec.tv_nsec)
    }
}

struct SQLiteDatabaseFingerprint: Equatable, Sendable {
    let path: String
    let main: SQLiteFileStamp
    let wal: SQLiteFileStamp
    let shm: SQLiteFileStamp

    init(path: String) {
        self.path = path
        main = SQLiteFileStamp(path: path)
        wal = SQLiteFileStamp(path: path + "-wal")
        shm = SQLiteFileStamp(path: path + "-shm")
    }

    var databaseExists: Bool {
        main.exists
    }
}

struct SQLiteRowReader {
    let statement: OpaquePointer

    var columnCount: Int32 {
        sqlite3_column_count(statement)
    }

    func type(_ index: Int32) -> Int32 {
        sqlite3_column_type(statement, index)
    }

    func isNull(_ index: Int32) -> Bool {
        type(index) == SQLITE_NULL
    }

    func text(_ index: Int32) -> String? {
        guard type(index) != SQLITE_NULL,
              let pointer = sqlite3_column_text(statement, index) else {
            return nil
        }
        let count = Int(sqlite3_column_bytes(statement, index))
        let buffer = UnsafeRawBufferPointer(start: pointer, count: count)
        return String(decoding: buffer, as: UTF8.self)
    }

    func int(_ index: Int32) -> Int64? {
        guard type(index) != SQLITE_NULL else { return nil }
        return sqlite3_column_int64(statement, index)
    }

    func double(_ index: Int32) -> Double? {
        guard type(index) != SQLITE_NULL else { return nil }
        return sqlite3_column_double(statement, index)
    }
}

final class PersistentSQLiteConnection: @unchecked Sendable {
    let path: String

    private let lock = NSLock()
    private var database: OpaquePointer?
    private var statements: [String: OpaquePointer] = [:]
    private var failedStatements: Set<String> = []
    private var columnsCache: [String: Set<String>] = [:]
    private var fingerprint: SQLiteDatabaseFingerprint
    private var lastSchemaVersion: Int64 = -1
    private(set) var openCount: Int = 0

    init(path: String) {
        self.path = CollectorParsing.expandPath(path)
        fingerprint = SQLiteDatabaseFingerprint(path: self.path)
    }

    deinit {
        closeLocked()
    }

    var databaseExists: Bool {
        lock.lock()
        defer { lock.unlock() }
        return SQLiteDatabaseFingerprint(path: path).databaseExists
    }

    @discardableResult
    func queryEach(
        _ sql: String,
        bindings: [SQLiteBinding] = [],
        row: (SQLiteRowReader) -> Void
    ) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard ensureOpenLocked(), let statement = statementLocked(sql) else { return false }

        sqlite3_reset(statement)
        sqlite3_clear_bindings(statement)
        bind(statement, bindings: bindings)

        let reader = SQLiteRowReader(statement: statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            row(reader)
        }
        sqlite3_reset(statement)
        sqlite3_clear_bindings(statement)
        return true
    }

    func tableColumns(_ table: String) -> Set<String> {
        lock.lock()
        defer { lock.unlock() }
        guard ensureOpenLocked() else { return [] }
        if let cached = columnsCache[table] {
            return cached
        }
        guard let statement = prepareLocked("PRAGMA table_info(\(quotedIdentifier(table)))") else {
            return []
        }
        defer { sqlite3_finalize(statement) }

        var columns: Set<String> = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let name = SQLiteRowReader(statement: statement).text(1) {
                columns.insert(name)
            }
        }
        columnsCache[table] = columns
        return columns
    }

    private func ensureOpenLocked() -> Bool {
        let current = SQLiteDatabaseFingerprint(path: path)
        if database != nil {
            guard current.databaseExists,
                  current.main.device == fingerprint.main.device,
                  current.main.inode == fingerprint.main.inode else {
                return openLocked(current: current)
            }
            if current != fingerprint {
                fingerprint = current
                refreshSchemaLocked()
            }
            return true
        }
        return openLocked(current: current)
    }

    private func openLocked(current: SQLiteDatabaseFingerprint) -> Bool {
        closeLocked()
        fingerprint = current
        guard current.databaseExists else { return false }

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        guard sqlite3_open_v2(path, &handle, flags, nil) == SQLITE_OK,
              let handle else {
            sqlite3_close(handle)
            return false
        }
        sqlite3_busy_timeout(handle, 200)
        _ = sqlite3_exec(handle, "PRAGMA query_only = ON;", nil, nil, nil)
        database = handle
        openCount += 1
        fingerprint = SQLiteDatabaseFingerprint(path: path)
        lastSchemaVersion = schemaVersionLocked() ?? -1
        return true
    }

    private func refreshSchemaLocked() {
        guard let version = schemaVersionLocked(), version != lastSchemaVersion else { return }
        for statement in statements.values {
            sqlite3_finalize(statement)
        }
        statements.removeAll()
        failedStatements.removeAll()
        columnsCache.removeAll()
        lastSchemaVersion = version
    }

    private func schemaVersionLocked() -> Int64? {
        guard let statement = prepareLocked("PRAGMA schema_version;") else { return nil }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return sqlite3_column_int64(statement, 0)
    }

    private func statementLocked(_ sql: String) -> OpaquePointer? {
        if let cached = statements[sql] {
            return cached
        }
        guard !failedStatements.contains(sql) else { return nil }
        guard let prepared = prepareLocked(sql) else {
            failedStatements.insert(sql)
            return nil
        }
        statements[sql] = prepared
        return prepared
    }

    private func prepareLocked(_ sql: String) -> OpaquePointer? {
        guard let database else { return nil }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK,
              let statement else {
            sqlite3_finalize(statement)
            return nil
        }
        return statement
    }

    private func bind(_ statement: OpaquePointer, bindings: [SQLiteBinding]) {
        for (offset, binding) in bindings.enumerated() {
            let index = Int32(offset + 1)
            switch binding {
            case .integer(let value):
                sqlite3_bind_int64(statement, index, value)
            case .real(let value):
                sqlite3_bind_double(statement, index, value)
            case .text(let value):
                let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                _ = value.withCString {
                    sqlite3_bind_text(statement, index, $0, -1, transient)
                }
            case .null:
                sqlite3_bind_null(statement, index)
            }
        }
    }

    private func closeLocked() {
        for statement in statements.values {
            sqlite3_finalize(statement)
        }
        statements.removeAll()
        failedStatements.removeAll()
        columnsCache.removeAll()
        if let database {
            sqlite3_close(database)
        }
        database = nil
    }

    private func quotedIdentifier(_ value: String) -> String {
        "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
