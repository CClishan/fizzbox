import Darwin
import Foundation
import Network
import Testing
@testable import FizzBoxCore

@Suite("CollectorParsingOverhaulTests")
struct CollectorParsingOverhaulTests {
    @Test func parsesISO8601VariantsAndRejectsInvalidDates() throws {
        let base = try #require(CollectorParsing.date(from: "2026-12-06T04:00:00Z"))
        #expect(CollectorParsing.date(from: "2026-12-06T12:00:00+08:00") == base)
        #expect(CollectorParsing.date(from: "2026-12-06T12:00:00+0800") == base)
        #expect(CollectorParsing.date(from: "2026-12-06T12:00:00+08") == base)
        #expect(CollectorParsing.date(from: "2026-12-06 12:00:00.123456+08:00")
            == base.addingTimeInterval(0.123456))
        #expect(CollectorParsing.date(from: "2026-02-29T00:00:00Z") == nil)
        #expect(CollectorParsing.date(from: "2024-02-29T00:00:00Z") != nil)
        #expect(CollectorParsing.date(from: "2026-13-01T00:00:00Z") == nil)
        #expect(CollectorParsing.date(from: "2026-01-01T24:00:00Z") == nil)
        #expect(CollectorParsing.date(from: "2026-01-01T00:60:00Z") == nil)
        #expect(CollectorParsing.date(from: "2026-01-01T23:59:60Z") != nil)
        let precise = try #require(CollectorParsing.date(from: "2026-01-01T00:00:00.123456789Z"))
        #expect(abs(precise.timeIntervalSince1970 - 1_767_225_600.123456789) < 0.000001)
        #expect(CollectorParsing.date(from: " 2026-01-01 00:00:00 ") != nil)
    }

    @Test func parsesUnixUnits() throws {
        let seconds = 1_767_225_600.0
        let expected = Date(timeIntervalSince1970: seconds)
        #expect(CollectorParsing.date(fromUnixNumber: seconds) == expected)
        #expect(CollectorParsing.date(fromUnixNumber: seconds * 1_000) == expected)
        #expect(CollectorParsing.date(fromUnixNumber: seconds * 1_000_000) == expected)
        #expect(CollectorParsing.date(fromUnixNumber: seconds * 1_000_000_000) == expected)
        #expect(CollectorParsing.date(fromUnixNumber: 0) == nil)
        #expect(CollectorParsing.date(fromUnixNumber: -1) == nil)
        #expect(CollectorParsing.date(fromUnixNumber: .infinity) == nil)
        #expect(CollectorParsing.date(fromUnixNumber: .nan) == nil)
    }

    @Test func dayWindowUsesHalfOpenLocalDay() throws {
        let now = testNoon()
        let window = DayWindow(containing: now)
        #expect(window.contains(window.startDate))
        #expect(!window.contains(window.endDate))
        #expect(window.end - window.start == 86_400)
        let start = try #require(CollectorParsing.date(from: window.isoStartString))
        #expect(abs(start.timeIntervalSince(window.startDate)) < 0.001)
        #expect(CollectorParsing.isToday(now, now: now))
        #expect(!CollectorParsing.isToday(window.startDate.addingTimeInterval(-1), now: now))
    }

    @Test func dateParserBenchmark() throws {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var strings: [String] = []
        strings.reserveCapacity(10_000)
        var expected: [Date] = []
        expected.reserveCapacity(10_000)
        let base = testNoon().timeIntervalSince1970
        for index in 0..<10_000 {
            let date = Date(timeIntervalSince1970: base + Double(index) * 17.25)
            strings.append(formatter.string(from: date))
            expected.append(date)
        }

        let started = CFAbsoluteTimeGetCurrent()
        var mismatches = 0
        for index in strings.indices {
            guard let parsed = CollectorParsing.date(from: strings[index]) else {
                mismatches += 1
                continue
            }
            if abs(parsed.timeIntervalSince(expected[index])) > 0.001 {
                mismatches += 1
            }
        }
        let elapsed = CFAbsoluteTimeGetCurrent() - started
        print("date-parser benchmark: 10000 dates in \(String(format: "%.3f", elapsed * 1_000)) ms")
        #expect(mismatches == 0)
        #expect(elapsed < 2.0)
    }

    @Test func sanitizeSummaryRedactsNormalizesAndTruncates() throws {
        let raw = "Use redact-fixture-alpha and ghp_abcdefgh plus Bearer abc.def "
            + "token=" + "redact-fixture-beta" + " redact-fixture-gamma npm_abcdefgh "
            + "-----BEGIN RSA PRIVATE KEY-----"
        let sanitized = try #require(CollectorParsing.sanitizeSummary(raw, maxLength: 300))
        #expect(sanitized.contains("redact-fixture-alpha"))
        #expect(!sanitized.contains("ghp_abcdefgh"))
        #expect(!sanitized.contains("Bearer abc.def"))
        #expect(!sanitized.contains("secret-value"))
        #expect(!sanitized.contains("npm_abcdefgh"))
        #expect(sanitized.contains("token=[redacted]"))
        #expect(!sanitized.contains("BEGIN"))
        let noise = try #require(CollectorParsing.sanitizeSummary("  a\tb  c\nnext "))
        #expect(noise == "a b c")
        let truncated = try #require(CollectorParsing.sanitizeSummary("abcdefghijklmnop", maxLength: 10))
        #expect(truncated.count == 10)
        #expect(CollectorParsing.sanitizeSummary("diff --git a b") == nil)
    }

    @Test func normalizesWorkspacePathsLexically() {
        #expect(CollectorParsing.normalizedWorkspacePath("/tmp/a/./b/../c//") == "/tmp/a/c")
        #expect(CollectorParsing.normalizedWorkspacePath("/") == "/")
        #expect(CollectorParsing.normalizedWorkspacePath("a/b/../c") == "a/c")
        #expect(CollectorParsing.normalizedWorkspacePath("") == nil)
    }

    @Test func persistentConnectionReusesHandleAcrossWalWritesAndSchemaChanges() throws {
        let database = try TempSQLite()
        try database.execute("PRAGMA journal_mode=WAL; PRAGMA wal_autocheckpoint=0;")
        try database.execute("CREATE TABLE items (id INTEGER PRIMARY KEY, name TEXT);")

        let connection = PersistentSQLiteConnection(path: database.url.path)
        #expect(connection.openCount == 0)
        #expect(connection.tableColumns("items") == ["id", "name"])
        #expect(connection.openCount == 1)

        var names: [String] = []
        #expect(connection.queryEach("SELECT name FROM items ORDER BY id") { row in
            if let name = row.text(0) {
                names.append(name)
            }
        })
        #expect(names.isEmpty)

        try database.execute("INSERT INTO items (name) VALUES ('first');")
        names.removeAll()
        #expect(connection.queryEach("SELECT name FROM items ORDER BY id") { row in
            if let name = row.text(0) {
                names.append(name)
            }
        })
        #expect(names == ["first"])
        #expect(connection.openCount == 1)

        try database.execute("INSERT INTO items (name) VALUES ('second');")
        names.removeAll()
        #expect(connection.queryEach("SELECT name FROM items ORDER BY id") { row in
            if let name = row.text(0) {
                names.append(name)
            }
        })
        #expect(names == ["first", "second"])
        #expect(connection.openCount == 1)

        try database.execute("ALTER TABLE items ADD COLUMN note TEXT;")
        #expect(connection.tableColumns("items") == ["id", "name", "note"])
        #expect(connection.openCount == 1)
    }
}

@Suite("T3CollectorOverhaulTests")
struct T3CollectorOverhaulTests {
    @Test func classifiesIncompleteAsNotCompleted() throws {
        let database = try TempSQLite()
        try createSchema(database)
        let now = testNoon()
        try insertThread(database, id: "incomplete-thread", title: "Incomplete", updatedAt: now)
        try insertRun(
            database,
            id: "incomplete-run",
            threadID: "incomplete-thread",
            ordinal: 1,
            status: "incomplete",
            startedAt: now.addingTimeInterval(-60),
            completedAt: now.addingTimeInterval(-30)
        )

        #expect(!T3CodeCollector.isCompletedStatus("incomplete"))
        #expect(!T3CodeCollector.isFailedStatus("incomplete"))
        #expect(!T3CodeCollector.isRunningStatus("incomplete"))
        let result = T3CodeCollector(dbPath: database.url.path).collect(now: now)
        #expect(result.sessions.isEmpty)
        #expect(result.completedCount == 0)
    }

    @Test func cacheExpiresCompletedSessionsAndInvalidatesOnWrites() throws {
        let database = try TempSQLite()
        try createSchema(database)
        let now = testNoon()
        try insertThread(database, id: "done", title: "Done", updatedAt: now)
        try insertRun(
            database,
            id: "done-run",
            threadID: "done",
            ordinal: 1,
            status: "completed",
            startedAt: now.addingTimeInterval(-120),
            completedAt: now.addingTimeInterval(-60)
        )

        let collector = T3CodeCollector(dbPath: database.url.path)
        let initial = collector.collect(now: now)
        #expect(initial.sessions.contains { $0.id == "t3-thread-done" })
        let cached = collector.collect(now: now)
        #expect(cached == initial)
        let expired = collector.collect(now: now.addingTimeInterval(16 * 60))
        #expect(expired.sessions.isEmpty)

        try insertThread(database, id: "new", title: "New", updatedAt: now)
        try insertRun(
            database,
            id: "new-run",
            threadID: "new",
            ordinal: 1,
            status: "running",
            startedAt: now.addingTimeInterval(-10),
            completedAt: nil
        )
        let refreshed = collector.collect(now: now)
        #expect(refreshed.sessions.contains { $0.id == "t3-thread-new" })

        try insertThread(database, id: "parent", title: "Parent", updatedAt: now)
        try insertRun(
            database,
            id: "parent-run",
            threadID: "parent",
            ordinal: 1,
            status: "running",
            startedAt: now.addingTimeInterval(-10),
            completedAt: nil
        )
        try insertThread(database, id: "child", title: "Child", updatedAt: now)
        try insertSubagent(
            database,
            id: "child-sub",
            threadID: "parent",
            childThreadID: "child",
            status: "running",
            startedAt: now.addingTimeInterval(-10),
            completedAt: nil
        )
        let withChildren = collector.collect(now: now)
        #expect(!withChildren.sessions.contains { $0.id == "t3-thread-child" })
        #expect(withChildren.sessions.contains { $0.id == "t3-thread-parent" && $0.status == .teamWork })
    }

    @Test func twoThousandRowBenchmark() throws {
        let database = try TempSQLite()
        try database.execute("PRAGMA journal_mode=WAL;")
        try createSchema(database)
        let now = testNoon()
        var sql = "BEGIN;"
        for index in 0..<2_000 {
            let updated = isoString(now.addingTimeInterval(-Double(index % 240)))
            let created = isoString(now.addingTimeInterval(-3_600))
            let started = isoString(now.addingTimeInterval(-120))
            let completed = isoString(now.addingTimeInterval(-60))
            sql += """
            INSERT INTO orchestration_v2_projection_threads
            (thread_id, project_id, title, default_provider, provider_instance_id,
             created_at, updated_at, archived_at, deleted_at, payload_json)
            VALUES ('thread-\(index)', NULL, 'Task \(index)', 'codex', 'codex',
                    \(sqlLiteral(created)), \(sqlLiteral(updated)), NULL, NULL, '{}');
            INSERT INTO orchestration_v2_projection_runs
            (run_id, thread_id, ordinal, provider, provider_instance_id, status,
             requested_at, completed_at, payload_json)
            VALUES ('run-\(index)', 'thread-\(index)', 1, 'codex', 'codex', 'completed',
                    \(sqlLiteral(started)), \(sqlLiteral(completed)), '{}');
            """
        }
        sql += "COMMIT;"
        try database.execute(sql)

        let collector = T3CodeCollector(dbPath: database.url.path)
        let started = CFAbsoluteTimeGetCurrent()
        let result = collector.collect(now: now)
        let cold = CFAbsoluteTimeGetCurrent() - started
        let hitStart = CFAbsoluteTimeGetCurrent()
        let hit = collector.collect(now: now)
        let hitElapsed = CFAbsoluteTimeGetCurrent() - hitStart
        print("t3 benchmark: 2000 rows cold \(String(format: "%.1f", cold * 1_000)) ms, cache hit \(String(format: "%.3f", hitElapsed * 1_000)) ms")
        #expect(result.sessions.count == 2_000)
        #expect(result.completedCount == 2_000)
        #expect(hit.sessions.count == 2_000)
        #expect(cold < 5.0)
    }

    private func createSchema(_ database: TempSQLite) throws {
        try database.execute(
            """
            CREATE TABLE projection_projects (
              project_id TEXT PRIMARY KEY,
              title TEXT,
              workspace_root TEXT
            );
            CREATE TABLE orchestration_v2_projection_threads (
              thread_id TEXT PRIMARY KEY,
              project_id TEXT,
              title TEXT,
              default_provider TEXT,
              provider_instance_id TEXT,
              created_at TEXT,
              updated_at TEXT,
              archived_at TEXT,
              deleted_at TEXT,
              payload_json TEXT
            );
            CREATE TABLE orchestration_v2_projection_runs (
              run_id TEXT PRIMARY KEY,
              thread_id TEXT,
              ordinal INTEGER,
              provider TEXT,
              provider_instance_id TEXT,
              status TEXT,
              requested_at TEXT,
              completed_at TEXT,
              payload_json TEXT
            );
            CREATE TABLE orchestration_v2_projection_runtime_requests (
              runtime_request_id TEXT PRIMARY KEY,
              thread_id TEXT,
              node_id TEXT,
              provider_turn_id TEXT,
              kind TEXT,
              status TEXT,
              created_at TEXT,
              resolved_at TEXT,
              payload_json TEXT
            );
            CREATE TABLE orchestration_v2_projection_subagents (
              subagent_id TEXT PRIMARY KEY,
              thread_id TEXT,
              run_id TEXT,
              parent_node_id TEXT,
              provider TEXT,
              driver TEXT,
              provider_instance_id TEXT,
              child_thread_id TEXT,
              status TEXT,
              started_at TEXT,
              completed_at TEXT,
              updated_at TEXT,
              payload_json TEXT
            );
            """
        )
    }

    private func insertThread(
        _ database: TempSQLite,
        id: String,
        title: String,
        updatedAt: Date
    ) throws {
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_threads
            (thread_id, project_id, title, default_provider, provider_instance_id,
             created_at, updated_at, archived_at, deleted_at, payload_json)
            VALUES (\(sqlLiteral(id)), NULL, \(sqlLiteral(title)), 'codex', 'codex',
                    \(sqlLiteral(isoString(updatedAt.addingTimeInterval(-3_600)))),
                    \(sqlLiteral(isoString(updatedAt))), NULL, NULL, '{}');
            """
        )
    }

    private func insertRun(
        _ database: TempSQLite,
        id: String,
        threadID: String,
        ordinal: Int64,
        status: String,
        startedAt: Date,
        completedAt: Date?
    ) throws {
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_runs
            (run_id, thread_id, ordinal, provider, provider_instance_id, status,
             requested_at, completed_at, payload_json)
            VALUES (\(sqlLiteral(id)), \(sqlLiteral(threadID)), \(ordinal), 'codex', 'codex',
                    \(sqlLiteral(status)), \(sqlLiteral(isoString(startedAt))),
                    \(completedAt.map { sqlLiteral(isoString($0)) } ?? "NULL"), '{}');
            """
        )
    }

    private func insertSubagent(
        _ database: TempSQLite,
        id: String,
        threadID: String,
        childThreadID: String,
        status: String,
        startedAt: Date,
        completedAt: Date?
    ) throws {
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_subagents
            (subagent_id, thread_id, run_id, parent_node_id, provider, driver,
             provider_instance_id, child_thread_id, status, started_at, completed_at,
             updated_at, payload_json)
            VALUES (\(sqlLiteral(id)), \(sqlLiteral(threadID)), NULL, NULL, 'codex', 'codex',
                    'codex', \(sqlLiteral(childThreadID)), \(sqlLiteral(status)),
                    \(sqlLiteral(isoString(startedAt))),
                    \(completedAt.map { sqlLiteral(isoString($0)) } ?? "NULL"),
                    \(sqlLiteral(isoString(completedAt ?? startedAt))), '{}');
            """
        )
    }
}

@Suite("CodexCollectorOverhaulTests")
struct CodexCollectorOverhaulTests {
    @Test func supportsSchemaWithoutMillisecondColumns() throws {
        let database = try TempSQLite()
        try database.execute(
            """
            CREATE TABLE threads (
              id TEXT PRIMARY KEY,
              rollout_path TEXT,
              created_at INTEGER,
              updated_at INTEGER,
              cwd TEXT,
              title TEXT,
              model_provider TEXT,
              archived INTEGER
            );
            """
        )
        let now = testNoon()
        try database.execute(
            """
            INSERT INTO threads VALUES
            ('legacy', NULL, \(unixSeconds(now.addingTimeInterval(-120))),
             \(unixSeconds(now.addingTimeInterval(-60))), '/tmp/legacy', 'Legacy', 'openai', 0);
            """
        )
        let result = CodexCollector(dbPath: database.url.path).collect(now: now)
        let session = try #require(result.sessions.first)
        #expect(session.id == "codex-legacy")
        #expect(session.durationSeconds == nil)
        #expect(result.activeSessionsToday == 1)
    }

    @Test func mapsFailureAndInputMarkersAndInvalidatesRolloutCache() throws {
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
        let failedURL = database.directory.file("failed.jsonl")
        let inputURL = database.directory.file("input.jsonl")
        try #"{"type":"event_msg","payload":{"type":"task_failed"}}"#
            .write(to: failedURL, atomically: true, encoding: .utf8)
        try #"{"type":"event_msg","payload":{"type":"request_user_input"}}"#
            .write(to: inputURL, atomically: true, encoding: .utf8)
        try database.execute(
            """
            INSERT INTO threads VALUES
            ('failed', \(sqlLiteral(failedURL.path)),
             \(unixSeconds(now.addingTimeInterval(-600))), \(unixSeconds(now.addingTimeInterval(-60))),
             0, 0, '/tmp/failed', 'Failed', 'openai', 0),
            ('input', \(sqlLiteral(inputURL.path)),
             \(unixSeconds(now.addingTimeInterval(-600))), \(unixSeconds(now.addingTimeInterval(-60))),
             0, 0, '/tmp/input', 'Input', 'openai', 0);
            """
        )
        let collector = CodexCollector(dbPath: database.url.path)
        let result = collector.collect(now: now)
        #expect(result.sessions.first { $0.id == "codex-failed" }?.status == .checkIn)
        #expect(result.sessions.first { $0.id == "codex-input" }?.status == .overToYou)

        let replacement = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"task_complete"}}
        """
        try replacement.write(to: inputURL, atomically: true, encoding: .utf8)
        let updated = collector.collect(now: now)
        #expect(updated.sessions.first { $0.id == "codex-input" }?.status == .allSet)
    }
}

@Suite("AntigravityCollectorOverhaulTests")
struct AntigravityCollectorOverhaulTests {
    @Test func doesNotFabricateDurationWithoutCreatedColumn() throws {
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
        let modified = now.addingTimeInterval(-60)
        try database.execute(
            """
            INSERT INTO conversation_summaries VALUES
            ('done', 'Done', 'CASCADE_RUN_STATUS_IDLE', 0,
             \(sqlLiteral(sqliteTimestamp(modified))),
             \(sqlLiteral(#"["file:///tmp/with%20space/project"]"#)), 0);
            """
        )
        let result = AntigravityCollector(dbPath: database.url.path).collect(now: now)
        let session = try #require(result.sessions.first)
        #expect(session.durationSeconds == nil)
        #expect(abs(session.startedAt.timeIntervalSince(modified)) < 0.001)
        #expect(session.workspacePath == "/tmp/with space/project")
    }

    @Test func usesCreatedTimeAndCountsAllToday() throws {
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
              created_time TEXT,
              killed INTEGER
            );
            """
        )
        let now = testNoon()
        let modified = now.addingTimeInterval(-60)
        var sql = "BEGIN;"
        for index in 0..<15 {
            sql += """
            INSERT INTO conversation_summaries VALUES
            ('c-\(index)', 'Conversation \(index)', 'CASCADE_RUN_STATUS_IDLE', 0,
             \(sqlLiteral(sqliteTimestamp(modified))), NULL,
             \(sqlLiteral(sqliteTimestamp(modified.addingTimeInterval(-120)))), 0);
            """
        }
        sql += "COMMIT;"
        try database.execute(sql)

        let result = AntigravityCollector(dbPath: database.url.path).collect(now: now)
        #expect(result.sessions.count == 15)
        #expect(result.completedCount == 15)
        #expect(result.activeSessionsToday == 15)
        #expect(result.sessions.allSatisfy { $0.durationSeconds == 120 })
        #expect(result.sessions.allSatisfy { $0.startedAt < $0.updatedAt })
    }
}

@Suite("StoreOverhaulTests")
@MainActor
struct StoreOverhaulTests {
    @Test func workingCountIncludesTeamWork() {
        let snapshot = FizzBoxSnapshot(sessions: [
            session(id: "on", status: .onIt),
            session(id: "team", status: .teamWork),
            session(id: "done", status: .allSet)
        ])
        #expect(snapshot.workingCount == 2)
    }

    @Test func restartsStartedAtWhenHookSessionReactivates() throws {
        let store = makeStore()
        let start = Date().addingTimeInterval(-120)
        store.handleIngest(
            IngestEvent(
                sessionId: "reactivate",
                agent: "claude",
                event: "Stop",
                timestamp: start
            )
        )
        #expect(store.snapshot.sessions.first?.status == .allSet)

        let resumed = start.addingTimeInterval(60)
        store.handleIngest(
            IngestEvent(
                sessionId: "reactivate",
                agent: "claude",
                event: "PreToolUse",
                timestamp: resumed
            )
        )
        let session = try #require(store.snapshot.sessions.first)
        #expect(session.status == .onIt)
        #expect(session.startedAt == resumed)
        #expect(session.completedAt == nil)
        #expect(session.durationSeconds == nil)
    }

    @Test func capsHookSessionID() throws {
        let store = makeStore()
        let longID = String(repeating: "a", count: 200)
        store.handleIngest(
            IngestEvent(sessionId: longID, agent: "claude", event: "PreToolUse")
        )
        let session = try #require(store.snapshot.sessions.first)
        #expect(session.id == "hook-claude-" + String(repeating: "a", count: 128))
    }

    @Test func skipsSnapshotAssignmentWhenDisplayStateIsUnchanged() {
        let store = makeStore()
        let now = testNoon()
        let batch = CollectionBatch(sessions: [session(id: "stable", status: .onIt, updatedAt: now)])
        store.applyCollection(batch, now: now)
        let generated = store.snapshot.generatedAt
        store.applyCollection(batch, now: now.addingTimeInterval(1))
        #expect(store.snapshot.generatedAt == generated)
    }

    @Test func deduplicatesIdenticalIDsKeepingNewest() {
        let store = makeStore()
        let now = testNoon()
        var older = session(id: "same", status: .onIt, updatedAt: now.addingTimeInterval(-60))
        older.title = "older"
        var newer = session(id: "same", status: .onIt, updatedAt: now)
        newer.title = "newer"
        store.applyCollection(CollectionBatch(sessions: [older, newer]), now: now)
        #expect(store.snapshot.sessions.count == 1)
        #expect(store.snapshot.sessions.first?.title == "newer")
    }

    @Test func deduplicatesAgainstOlderWorkspaceSessionWhenNewerT3SessionExists() {
        let store = makeStore()
        let now = testNoon()
        let older = now.addingTimeInterval(-20 * 60)
        let codex = AgentSession(
            id: "codex-shared",
            agent: .codex,
            source: .codexLocal,
            status: .onIt,
            title: "Codex shared",
            startedAt: older.addingTimeInterval(-60),
            updatedAt: older,
            workspacePath: "/tmp/shared-workspace"
        )
        let t3Older = AgentSession(
            id: "t3-older",
            agent: .codex,
            source: .t3Code,
            status: .onIt,
            title: "T3 older",
            startedAt: older.addingTimeInterval(-60),
            updatedAt: older,
            workspacePath: "/tmp/shared-workspace"
        )
        let t3Newer = AgentSession(
            id: "t3-newer",
            agent: .codex,
            source: .t3Code,
            status: .onIt,
            title: "T3 newer",
            startedAt: now.addingTimeInterval(-60),
            updatedAt: now,
            workspacePath: "/tmp/shared-workspace"
        )

        store.applyCollection(CollectionBatch(sessions: [codex, t3Older, t3Newer]), now: now)

        #expect(store.snapshot.sessions.count == 2)
        #expect(!store.snapshot.sessions.contains { $0.id == "codex-shared" })
        #expect(store.snapshot.sessions.contains { $0.id == "t3-older" })
        #expect(store.snapshot.sessions.contains { $0.id == "t3-newer" })
    }

    private func makeStore() -> FizzBoxStore {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("fizzbox-overhaul-\(UUID().uuidString)")
            .path
        let installer = HookInstaller(
            claudeSettingsPath: "\(base)/claude.json",
            cursorHooksPath: "\(base)/cursor.json",
            hookScriptPath: "\(base)/hook.sh",
            t3DBPath: "\(base)/t3.sqlite",
            codexDBPath: "\(base)/codex.sqlite",
            antigravityDBPath: "\(base)/antigravity.sqlite"
        )
        return FizzBoxStore(
            snapshot: FizzBoxSnapshot(pairingCode: "123456"),
            hookStatus: HookStatus(lastMessage: "test"),
            t3Collector: T3CodeCollector(dbPath: "\(base)/missing-t3.sqlite"),
            codexCollector: CodexCollector(dbPath: "\(base)/missing-codex.sqlite"),
            antigravityCollector: AntigravityCollector(dbPath: "\(base)/missing-antigravity.sqlite"),
            hookInstaller: installer,
            defaults: UserDefaults(suiteName: "fizzbox.overhaul.\(UUID().uuidString)") ?? .standard,
            loadPersistedState: false,
            preferredPort: 0,
            pollInterval: 10
        )
    }

    private func session(
        id: String,
        status: AgentStatus,
        updatedAt: Date = Date()
    ) -> AgentSession {
        AgentSession(
            id: id,
            agent: .claude,
            source: .claudeHook,
            status: status,
            title: id,
            startedAt: updatedAt.addingTimeInterval(-60),
            updatedAt: updatedAt
        )
    }
}

@Suite("LocalServerOverhaulTests")
struct LocalServerOverhaulTests {
    @Test func rejectsContentLengthOverflowAndConflicts() async throws {
        let server = LocalServer(preferredPort: 0)
        let port = try server.start()
        defer { server.stop() }

        let overflow = try await rawExchange(
            port: port,
            request: httpRequest(headers: "Content-Length: 999999999999999999999999\r\n", body: "")
        )
        #expect(overflow.contains("400"))

        let oversized = try await rawExchange(
            port: port,
            request: httpRequest(headers: "Content-Length: 1048577\r\n", body: "")
        )
        #expect(oversized.contains("400"))

        let conflict = try await rawExchange(
            port: port,
            request: httpRequest(headers: "Content-Length: 1\r\nContent-Length: 2\r\n", body: "x")
        )
        #expect(conflict.contains("400"))
    }

    @Test func recognizesLoopbackRanges() throws {
        let ipv4 = try #require(IPv4Address("127.0.0.2"))
        #expect(LocalServer.isLoopbackHost(.ipv4(ipv4)))
        let other = try #require(IPv4Address("10.0.0.1"))
        #expect(!LocalServer.isLoopbackHost(.ipv4(other)))
        let loopback6 = try #require(IPv6Address("::1"))
        #expect(LocalServer.isLoopbackHost(.ipv6(loopback6)))
        let mapped = try #require(IPv6Address("::ffff:127.0.0.1"))
        #expect(LocalServer.isLoopbackHost(.ipv6(mapped)))
        let mappedOther = try #require(IPv6Address("::ffff:10.0.0.1"))
        #expect(!LocalServer.isLoopbackHost(.ipv6(mappedOther)))
    }

    @Test func broadcastFastPathWithNoClients() {
        let server = LocalServer(preferredPort: 0)
        #expect(server.webSocketClientCount == 0)
        server.broadcast(snapshot: FizzBoxSnapshot())
        #expect(server.webSocketClientCount == 0)
    }

    @Test func massiveCloseFrameClosesConnection() async throws {
        let server = LocalServer(preferredPort: 0)
        let port = try server.start()
        defer { server.stop() }

        let client = try RawTCPClient(port: port, timeout: 2)
        defer { client.close() }
        let key = Data(repeating: 7, count: 16).base64EncodedString()
        let handshake = "GET /ws HTTP/1.1\r\n"
            + "Host: 127.0.0.1\r\n"
            + "Upgrade: websocket\r\n"
            + "Connection: Upgrade\r\n"
            + "Sec-WebSocket-Key: \(key)\r\n"
            + "Sec-WebSocket-Version: 13\r\n\r\n"
        try client.send(Data(handshake.utf8))
        _ = client.readUntil(timeout: 1) { $0.contains(Data("\r\n\r\n".utf8)) }

        var frame = Data([0x88, 0x80 | 126, 0x00, 0xC8])
        let mask: [UInt8] = [1, 2, 3, 4]
        frame.append(contentsOf: mask)
        let payload = [UInt8](repeating: 0, count: 200)
        frame.append(contentsOf: payload.enumerated().map { $0.element ^ mask[$0.offset & 3] })
        try client.send(frame)

        let closed = client.waitForClose(timeout: 2)
        #expect(closed)
    }

    @Test func lanRateLimiterBlocksValidCodeAndLoopbackStaysExempt() async throws {
        let server = LocalServer(preferredPort: 0, pairingCodeProvider: { "654321" })
        let port = try server.start()
        defer { server.stop() }
        guard let lanURL = server.computeLANURL(port: port),
              let base = URL(string: lanURL) else {
            return
        }
        let host = try #require(base.host)
        var statuses: [Int] = []
        var retryAfter: String?
        for index in 0..<10 {
            let url = try #require(URL(string: "http://\(host):\(port)/api/state?code=000000"))
            let (_, response) = try await URLSession.shared.data(from: url)
            let http = response as? HTTPURLResponse
            statuses.append(http?.statusCode ?? 0)
            if index == 9 {
                retryAfter = http?.value(forHTTPHeaderField: "Retry-After")
            }
        }
        #expect(statuses.dropLast().allSatisfy { $0 == 401 })
        #expect(statuses.last == 429)
        #expect(retryAfter == "60")

        let valid = try #require(URL(string: "http://\(host):\(port)/api/state?code=654321"))
        let (_, validResponse) = try await URLSession.shared.data(from: valid)
        let http = try #require(validResponse as? HTTPURLResponse)
        #expect(http.statusCode == 429)
        #expect(http.value(forHTTPHeaderField: "Retry-After") == "60")

        let loopback = try #require(URL(string: "http://127.0.0.1:\(port)/api/state"))
        let (_, loopbackResponse) = try await URLSession.shared.data(from: loopback)
        #expect((loopbackResponse as? HTTPURLResponse)?.statusCode == 200)
    }

    @Test func htmlCacheInvalidatesOnProviderChange() async throws {
        let box = LockedString("<html>one</html>")
        let server = LocalServer(preferredPort: 0, htmlProvider: { box.value })
        let port = try server.start()
        defer { server.stop() }
        let url = try #require(URL(string: "http://127.0.0.1:\(port)/"))
        let (first, _) = try await URLSession.shared.data(from: url)
        #expect(String(decoding: first, as: UTF8.self).contains("one"))
        box.value = "<html>two</html>"
        server.setHTMLProvider { box.value }
        let (second, _) = try await URLSession.shared.data(from: url)
        #expect(String(decoding: second, as: UTF8.self).contains("two"))
    }

    private func httpRequest(headers: String, body: String) -> Data {
        Data("POST /api/event HTTP/1.1\r\nHost: 127.0.0.1\r\n\(headers)\r\n\(body)".utf8)
    }

    private func rawExchange(port: Int, request: Data) async throws -> String {
        try await Task.detached {
            let client = try RawTCPClient(port: port, timeout: 2)
            defer { client.close() }
            try client.send(request)
            let response = client.readUntilClose(timeout: 2)
            return String(decoding: response, as: UTF8.self)
        }.value
    }
}

@Suite("SystemAndHookOverhaulTests")
struct SystemAndHookOverhaulTests {
    @Test func systemMetricsSamplesWithoutTrapping() {
        let metrics = SystemMetrics()
        _ = metrics.sampleCPUUsage()
        let value = metrics.sampleCPUUsage()
        #expect((0...100).contains(value))
    }

    @Test func writesAndRemovesRuntimePortAndKeepsDefaultURL() throws {
        let directory = try TempDirectory()
        let script = directory.file("hook.sh")
        let installer = HookInstaller(
            claudeSettingsPath: directory.file("claude.json").path,
            cursorHooksPath: directory.file("cursor.json").path,
            hookScriptPath: script.path,
            t3DBPath: directory.file("t3.sqlite").path,
            codexDBPath: directory.file("codex.sqlite").path,
            antigravityDBPath: directory.file("antigravity.sqlite").path
        )
        try installer.installClaudeHooks()
        let text = try String(contentsOf: script, encoding: .utf8)
        #expect(text.contains("http://127.0.0.1:41731/api/event"))
        #expect(text.contains("port_file"))

        installer.writeRuntimePort(50_123)
        let portFile = directory.file("port")
        #expect(try String(contentsOf: portFile, encoding: .utf8) == "50123\n")
        installer.removeRuntimePort()
        #expect(!FileManager.default.fileExists(atPath: portFile.path))
    }

    @Test func uninstallWithoutHooksKeyIsNoOp() throws {
        let directory = try TempDirectory()
        let settings = directory.file("settings.json")
        let original = Data(#"{"theme":"dark"}"#.utf8)
        try original.write(to: settings)
        let installer = HookInstaller(
            claudeSettingsPath: settings.path,
            cursorHooksPath: directory.file("cursor.json").path,
            hookScriptPath: directory.file("hook.sh").path,
            t3DBPath: directory.file("t3.sqlite").path,
            codexDBPath: directory.file("codex.sqlite").path,
            antigravityDBPath: directory.file("antigravity.sqlite").path
        )
        try installer.uninstallClaudeHooks()
        #expect(try Data(contentsOf: settings) == original)
    }

    @Test func preservesSymlinkedSettingsFile() throws {
        let directory = try TempDirectory()
        let target = directory.file("real-settings.json")
        let link = directory.file("settings.json")
        try Data(#"{"theme":"dark"}"#.utf8).write(to: target)
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: target.path)

        let installer = HookInstaller(
            claudeSettingsPath: link.path,
            cursorHooksPath: directory.file("cursor.json").path,
            hookScriptPath: directory.file("hook.sh").path,
            t3DBPath: directory.file("t3.sqlite").path,
            codexDBPath: directory.file("codex.sqlite").path,
            antigravityDBPath: directory.file("antigravity.sqlite").path
        )
        try installer.installClaudeHooks()

        let attributes = try FileManager.default.attributesOfItem(atPath: link.path)
        #expect(attributes[.type] as? FileAttributeType == .typeSymbolicLink)
        let targetText = try String(contentsOf: target, encoding: .utf8)
        #expect(targetText.contains("UserPromptSubmit"))
    }
}

private func sqliteTimestamp(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSSSSxxxxx"
    return formatter.string(from: date)
}

private final class RawTCPClient {
    enum ReadResult {
        case data(Data)
        case closed
        case timeout
    }

    private let descriptor: Int32

    init(port: Int, timeout: TimeInterval) throws {
        descriptor = socket(AF_INET, SOCK_STREAM, 0)
        guard descriptor >= 0 else {
            throw TestDatabaseError(message: "socket failed")
        }
        var receiveTimeout = timeval(
            tv_sec: Int(timeout),
            tv_usec: suseconds_t((timeout - Double(Int(timeout))) * 1_000_000)
        )
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &receiveTimeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(descriptor, SOL_SOCKET, SO_SNDTIMEO, &receiveTimeout, socklen_t(MemoryLayout<timeval>.size))

        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = in_port_t(port).bigEndian
        address.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        let result = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard result == 0 else {
            Darwin.close(descriptor)
            throw TestDatabaseError(message: "connect failed")
        }
    }

    func close() {
        Darwin.close(descriptor)
    }

    func send(_ data: Data) throws {
        var offset = 0
        while offset < data.count {
            let written = data.withUnsafeBytes { raw in
                Darwin.write(descriptor, raw.baseAddress?.advanced(by: offset), data.count - offset)
            }
            guard written > 0 else {
                throw TestDatabaseError(message: "write failed")
            }
            offset += written
        }
    }

    func readChunk() -> ReadResult {
        var buffer = [UInt8](repeating: 0, count: 65_536)
        let count = buffer.withUnsafeMutableBytes { raw in
            Darwin.read(descriptor, raw.baseAddress, raw.count)
        }
        if count > 0 {
            return .data(Data(buffer[0..<count]))
        }
        if count == 0 {
            return .closed
        }
        return errno == EAGAIN || errno == EWOULDBLOCK ? .timeout : .closed
    }

    func readUntil(timeout: TimeInterval, predicate: (Data) -> Bool) -> Data {
        let deadline = Date().addingTimeInterval(timeout)
        var received = Data()
        while Date() < deadline {
            switch readChunk() {
            case .data(let data):
                received.append(data)
                if predicate(received) {
                    return received
                }
            case .closed:
                return received
            case .timeout:
                continue
            }
        }
        return received
    }

    func readUntilClose(timeout: TimeInterval) -> Data {
        let deadline = Date().addingTimeInterval(timeout)
        var received = Data()
        while Date() < deadline {
            switch readChunk() {
            case .data(let data):
                received.append(data)
            case .closed:
                return received
            case .timeout:
                continue
            }
        }
        return received
    }

    func waitForClose(timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            switch readChunk() {
            case .closed:
                return true
            case .data:
                continue
            case .timeout:
                continue
            }
        }
        return false
    }
}

private final class LockedString: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: String

    init(_ value: String) {
        storage = value
    }

    var value: String {
        get {
            lock.lock()
            defer { lock.unlock() }
            return storage
        }
        set {
            lock.lock()
            storage = newValue
            lock.unlock()
        }
    }
}
