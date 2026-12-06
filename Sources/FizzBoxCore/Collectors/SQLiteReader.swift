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
