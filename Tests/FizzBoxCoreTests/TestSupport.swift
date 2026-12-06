import Foundation
import SQLite3

final class TempDirectory {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("fizzbox-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    func file(_ name: String) -> URL {
        url.appendingPathComponent(name)
    }
}

final class TempSQLite {
    let directory: TempDirectory
    let url: URL
    private var database: OpaquePointer?

    init() throws {
        directory = try TempDirectory()
        url = directory.file("test.sqlite")
        let result = sqlite3_open_v2(
            url.path,
            &database,
            SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE,
            nil
        )
        guard result == SQLITE_OK, database != nil else {
            throw TestDatabaseError(message: "Unable to open temporary SQLite database.")
        }
    }

    deinit {
        sqlite3_close(database)
    }

    func execute(_ sql: String) throws {
        guard let database else {
            throw TestDatabaseError(message: "Database is closed.")
        }
        var errorMessage: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(database, sql, nil, nil, &errorMessage)
        guard result == SQLITE_OK else {
            let message = errorMessage.map { String(cString: $0) } ?? "Unknown SQLite error."
            sqlite3_free(errorMessage)
            throw TestDatabaseError(message: message)
        }
    }
}

struct TestDatabaseError: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}

func sqlLiteral(_ value: String) -> String {
    "'" + value.replacingOccurrences(of: "'", with: "''") + "'"
}

func sqlLiteral(_ value: Int64) -> String {
    String(value)
}

func isoString(_ date: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.string(from: date)
}

func unixSeconds(_ date: Date) -> Int64 {
    Int64(date.timeIntervalSince1970)
}

func testNoon() -> Date {
    Calendar.current.date(
        from: DateComponents(year: 2026, month: 12, day: 6, hour: 12)
    ) ?? Date()
}
