import Foundation
import Testing
@testable import FizzBoxCore

@Suite("LocalCollectorTests")
struct LocalCollectorTests {
    @Test func codexUsesUnixTimestampsAndRolloutTail() throws {
        let database = try TempSQLite()
        try database.execute(
            """
            CREATE TABLE threads (
              id TEXT PRIMARY KEY,
              rollout_path TEXT,
              created_at INTEGER,
              updated_at INTEGER,
              created_at_ms INTEGER,
              updated_at_ms INTEGER,
              cwd TEXT,
              title TEXT,
              model_provider TEXT,
              archived INTEGER
            );
            """
        )

        let now = testNoon()
        let rolloutURL = database.directory.file("rollout.jsonl")
        let rollout = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"response_item","payload":{"type":"function_call"}}
        {"type":"event_msg","payload":{"type":"task_complete"}}
        """
        try rollout.write(to: rolloutURL, atomically: true, encoding: .utf8)

        let recentCreated = now.addingTimeInterval(-120)
        let recentUpdated = now.addingTimeInterval(-60)
        let oldUpdated = now.addingTimeInterval(-30 * 60)
        try database.execute(
            """
            INSERT INTO threads VALUES
            ('codex-recent', \(sqlLiteral(rolloutURL.path)),
             \(unixSeconds(recentCreated)), \(unixSeconds(recentUpdated)),
             \(Int64(recentCreated.timeIntervalSince1970 * 1_000)),
             \(Int64(recentUpdated.timeIntervalSince1970 * 1_000)),
             '/tmp/codex-project', 'Codex task', 'openai', 0),
            ('codex-old', NULL,
             \(unixSeconds(now.addingTimeInterval(-3_600))),
             \(unixSeconds(oldUpdated)),
             0, 0, '/tmp/codex-old', 'Old task', 'openai', 0);
            """
        )

        let collector = CodexCollector(dbPath: database.url.path)
        let result = collector.collect(now: now)

        let session = try #require(result.sessions.first { $0.id == "codex-codex-recent" })
        #expect(session.status == .allSet)
        #expect(session.durationSeconds == 60)
        #expect(session.projectName == "codex-project")
        #expect(session.targetBundleID == AgentKind.codex.defaultBundleID)
        #expect(!result.sessions.contains { $0.id == "codex-codex-old" })
        #expect(result.activeSessionsToday == 2)
    }

    @Test func antigravityParsesSQLiteFractionalTimestamp() throws {
        let database = try TempSQLite()
        try database.execute(
            """
            CREATE TABLE conversation_summaries (
              conversation_id TEXT PRIMARY KEY,
              title TEXT,
              status TEXT,
              not_fully_idle INTEGER,
              last_modified_time TEXT,
              workspace_uris TEXT,
              killed INTEGER
            );
            """
        )

        let now = testNoon()
        try database.execute(
            """
            INSERT INTO conversation_summaries VALUES
            ('agy-busy', 'Busy conversation', 'CASCADE_RUN_STATUS_IDLE', 1,
             \(sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-120)))),
             \(sqlLiteral(#"["file:///tmp/antigravity-project"]"#)), 0),
            ('agy-done', 'Done conversation', 'CASCADE_RUN_STATUS_IDLE', 0,
             \(sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-30)))),
             \(sqlLiteral(#"["file:///tmp/antigravity-done"]"#)), 0),
            ('agy-old', 'Old conversation', 'CASCADE_RUN_STATUS_IDLE', 0,
             \(sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-20 * 60)))),
             NULL, 0);
            """
        )

        let collector = AntigravityCollector(dbPath: database.url.path)
        let result = collector.collect(now: now)

        let busy = try #require(result.sessions.first { $0.id == "antigravity-agy-busy" })
        #expect(busy.status == .onIt)
        #expect(busy.workspacePath == "/tmp/antigravity-project")
        #expect(busy.projectName == "antigravity-project")

        let done = try #require(result.sessions.first { $0.id == "antigravity-agy-done" })
        #expect(done.status == .allSet)
        #expect(done.agent == .antigravity)
        #expect(done.source == .antigravityLocal)

        #expect(!result.sessions.contains { $0.id == "antigravity-agy-old" })
        #expect(result.completedCount == 2)
    }

    private func sqliteTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "y" + "yyy-MM-dd HH:mm:ss.SSSSSSxxxxx"
        return formatter.string(from: date)
    }
}
