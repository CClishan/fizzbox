import Foundation
import Testing
@testable import FizzBoxCore

@Suite("T3CodeCollectorTests")
struct T3CodeCollectorTests {
    @Test func mapsRunsRequestsSubagentsAndDailyCounts() throws {
        let database = try TempSQLite()
        try createSchema(database)

        let now = testNoon()
        let workspace = "/tmp/fizzbox-project"
        try database.execute(
            """
            INSERT INTO projection_projects VALUES
            ('p1', 'FizzBox', \(sqlLiteral(workspace)));
            """
        )

        try insertThread(
            database,
            id: "thread-running",
            title: "Running task",
            updatedAt: now.addingTimeInterval(-20)
        )
        try insertRun(
            database,
            id: "run-running",
            threadID: "thread-running",
            ordinal: 1,
            status: "running",
            startedAt: now.addingTimeInterval(-90),
            completedAt: nil
        )

        try insertThread(
            database,
            id: "thread-approval",
            title: "Approval task",
            updatedAt: now.addingTimeInterval(-20)
        )
        try insertRun(
            database,
            id: "run-approval",
            threadID: "thread-approval",
            ordinal: 1,
            status: "running",
            startedAt: now.addingTimeInterval(-120),
            completedAt: nil
        )
        try insertRequest(
            database,
            id: "request-approval",
            threadID: "thread-approval",
            kind: "permission_request",
            createdAt: now.addingTimeInterval(-15),
            payload: #"{"question":"Allow deploy to staging?"}"#
        )

        try insertThread(
            database,
            id: "thread-question",
            title: "Question task",
            updatedAt: now.addingTimeInterval(-30)
        )
        try insertRun(
            database,
            id: "run-question",
            threadID: "thread-question",
            ordinal: 1,
            status: "running",
            startedAt: now.addingTimeInterval(-200),
            completedAt: nil
        )
        try insertRequest(
            database,
            id: "request-question",
            threadID: "thread-question",
            kind: "plan_question",
            createdAt: now.addingTimeInterval(-10),
            payload: #"{"prompt":"Use token test-token to continue?"}"#
        )

        try insertThread(
            database,
            id: "thread-failed",
            title: "Failed task",
            updatedAt: now.addingTimeInterval(-300)
        )
        try insertRun(
            database,
            id: "run-failed",
            threadID: "thread-failed",
            ordinal: 1,
            status: "failed",
            startedAt: now.addingTimeInterval(-400),
            completedAt: now.addingTimeInterval(-300)
        )

        try insertThread(
            database,
            id: "thread-completed",
            title: "Completed task",
            updatedAt: now.addingTimeInterval(-100)
        )
        try insertRun(
            database,
            id: "run-completed",
            threadID: "thread-completed",
            ordinal: 2,
            status: "completed",
            startedAt: now.addingTimeInterval(-600),
            completedAt: now.addingTimeInterval(-100)
        )

        try insertThread(
            database,
            id: "thread-archived",
            title: "Archived task",
            updatedAt: now,
            archivedAt: now
        )
        try insertRequest(
            database,
            id: "request-archived",
            threadID: "thread-archived",
            kind: "permission_request",
            createdAt: now,
            payload: #"{"question":"Should not appear"}"#
        )
        try insertSubagent(
            database,
            id: "sub-archived",
            threadID: "thread-archived",
            childThreadID: "thread:archived-child",
            provider: "claude",
            status: "running",
            startedAt: now.addingTimeInterval(-30),
            completedAt: nil,
            payload: #"{"title":"Archived subagent"}"#
        )

        try insertThread(
            database,
            id: "thread-parent",
            title: "Parent task",
            updatedAt: now.addingTimeInterval(-20)
        )
        try insertRun(
            database,
            id: "run-parent",
            threadID: "thread-parent",
            ordinal: 1,
            status: "running",
            startedAt: now.addingTimeInterval(-100),
            completedAt: nil
        )
        try insertThread(
            database,
            id: "thread:delegated-task:child1",
            title: "Delegated child",
            updatedAt: now
        )
        try insertSubagent(
            database,
            id: "sub-running",
            threadID: "thread-parent",
            childThreadID: "thread:delegated-task:child1",
            provider: "claude",
            status: "running",
            startedAt: now.addingTimeInterval(-60),
            completedAt: nil,
            payload: #"{"title":"Research cache"}"#
        )

        let collector = T3CodeCollector(dbPath: database.url.path)
        let result = collector.collect(now: now)

        let running = try #require(result.sessions.first { $0.title == "Running task" })
        #expect(running.status == .onIt)
        #expect(running.agent == .codex)
        #expect(running.source == .t3Code)
        #expect(running.orchestratedByT3)
        #expect(running.workspacePath == workspace)

        let approval = try #require(result.sessions.first { $0.title == "Approval task" })
        #expect(approval.status == .yourTurn)
        #expect(approval.promptSummary == "Allow deploy to staging?")

        let question = try #require(result.sessions.first { $0.title == "Question task" })
        #expect(question.status == .overToYou)
        #expect(question.promptSummary?.contains("very-sensitive-value") == false)
        #expect(question.promptSummary?.count ?? 0 <= 80)

        let failed = try #require(result.sessions.first { $0.title == "Failed task" })
        #expect(failed.status == .checkIn)

        let completed = try #require(result.sessions.first { $0.title == "Completed task" })
        #expect(completed.status == .allSet)
        #expect(completed.durationSeconds == 500)

        #expect(!result.sessions.contains { $0.title == "Archived task" })
        #expect(!result.sessions.contains { $0.id == "t3-subagent-sub-archived" })
        #expect(!result.sessions.contains { $0.id == "t3-thread-thread:delegated-task:child1" })

        let subagent = try #require(result.sessions.first { $0.id == "t3-subagent-sub-running" })
        #expect(subagent.status == .onIt)
        #expect(subagent.title == "Research cache")
        #expect(subagent.isSubagent)
        #expect(subagent.orchestratedByT3)
        #expect(subagent.agent == .claude)
        let parent = try #require(result.sessions.first { $0.id == "t3-thread-thread-parent" })
        #expect(parent.status == .teamWork)
        #expect(parent.activeSubagentCount == 1)
        #expect(running.activeSubagentCount == nil)

        #expect(result.completedCount == 1)
        #expect(result.askedYouCount == 2)
        #expect(result.activeSessionsToday >= 5)
    }

    @Test func tracksOnlyRunningChildrenAndKeepsUserRequestsFirst() throws {
        let database = try TempSQLite()
        try createSchema(database)
        let now = testNoon()
        let startedAt = now.addingTimeInterval(-720)
        try insertThread(database, id: "parent", title: "Parent", updatedAt: startedAt)
        try insertRun(database, id: "run-parent", threadID: "parent", ordinal: 1,
                      status: "completed", startedAt: startedAt, completedAt: startedAt)
        for child in ["first", "second", "finished"] {
            try insertSubagent(database, id: child, threadID: "parent", childThreadID: child,
                               provider: "codex", status: child == "finished" ? "completed" : "running",
                               startedAt: startedAt, completedAt: child == "finished" ? now : nil, payload: "{}")
        }

        let collector = T3CodeCollector(dbPath: database.url.path)
        func parent() throws -> AgentSession {
            try #require(collector.collect(now: now).sessions.first { $0.id == "t3-thread-parent" })
        }

        #expect(try parent().status == .teamWork)
        #expect(try parent().activeSubagentCount == 2)
        try insertRequest(database, id: "child-request", threadID: "second", kind: "permission_request",
                          createdAt: now, payload: "{}")
        #expect(try parent().activeSubagentCount == 1)
        let child = try #require(collector.collect(now: now).sessions.first { $0.id == "t3-subagent-second" })
        #expect(child.status == .yourTurn)

        try insertRequest(database, id: "parent-request", threadID: "parent", kind: "plan_question",
                          createdAt: now, payload: "{}")
        #expect(try parent().status == .overToYou)
        #expect(try parent().activeSubagentCount == nil)

        try database.execute("""
            UPDATE orchestration_v2_projection_runtime_requests SET resolved_at = \(sqlLiteral(isoString(now)));
            UPDATE orchestration_v2_projection_subagents SET status = 'completed', completed_at = \(sqlLiteral(isoString(now)));
            """)
        #expect(try parent().status == .allSet)
        #expect(try parent().activeSubagentCount == nil)
    }

    @Test func missingDatabaseAndMissingTablesReturnEmpty() throws {
        let directory = try TempDirectory()
        let missing = T3CodeCollector(dbPath: directory.file("missing.sqlite").path)
        #expect(missing.collect().sessions.isEmpty)

        let emptyDatabase = try TempSQLite()
        try emptyDatabase.execute("CREATE TABLE unrelated (id TEXT);")
        let collector = T3CodeCollector(dbPath: emptyDatabase.url.path)
        #expect(collector.collect().sessions.isEmpty)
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
            CREATE TABLE orchestration_v2_projection_provider_turns (
              provider_turn_id TEXT PRIMARY KEY,
              thread_id TEXT,
              status TEXT,
              started_at TEXT,
              completed_at TEXT
            );
            """
        )
    }

    private func insertThread(
        _ database: TempSQLite,
        id: String,
        title: String,
        updatedAt: Date,
        archivedAt: Date? = nil
    ) throws {
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_threads
            (thread_id, project_id, title, default_provider, provider_instance_id,
             created_at, updated_at, archived_at, deleted_at, payload_json)
            VALUES (
              \(sqlLiteral(id)), 'p1', \(sqlLiteral(title)), 'codex', 'codex',
              \(sqlLiteral(isoString(updatedAt.addingTimeInterval(-3_600)))),
              \(sqlLiteral(isoString(updatedAt))),
              \(archivedAt.map { sqlLiteral(isoString($0)) } ?? "NULL"),
              NULL, '{}'
            );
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
        var payload: [String: Any] = ["status": status, "startedAt": isoString(startedAt)]
        if let completedAt {
            payload["completedAt"] = isoString(completedAt)
        }
        let payloadData = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        let payloadString = String(decoding: payloadData, as: UTF8.self)
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_runs
            (run_id, thread_id, ordinal, provider, provider_instance_id, status,
             requested_at, completed_at, payload_json)
            VALUES (
              \(sqlLiteral(id)), \(sqlLiteral(threadID)), \(ordinal), 'codex', 'codex',
              \(sqlLiteral(status)),
              \(sqlLiteral(isoString(startedAt))),
              \(completedAt.map { sqlLiteral(isoString($0)) } ?? "NULL"),
              \(sqlLiteral(payloadString))
            );
            """
        )
    }

    private func insertRequest(
        _ database: TempSQLite,
        id: String,
        threadID: String,
        kind: String,
        createdAt: Date,
        payload: String,
        resolvedAt: Date? = nil
    ) throws {
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_runtime_requests
            (runtime_request_id, thread_id, node_id, provider_turn_id, kind, status,
             created_at, resolved_at, payload_json)
            VALUES (
              \(sqlLiteral(id)), \(sqlLiteral(threadID)), 'node-1', 'turn-1',
              \(sqlLiteral(kind)), 'pending',
              \(sqlLiteral(isoString(createdAt))),
              \(resolvedAt.map { sqlLiteral(isoString($0)) } ?? "NULL"),
              \(sqlLiteral(payload))
            );
            """
        )
    }

    private func insertSubagent(
        _ database: TempSQLite,
        id: String,
        threadID: String,
        childThreadID: String,
        provider: String,
        status: String,
        startedAt: Date,
        completedAt: Date?,
        payload: String
    ) throws {
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_subagents
            (subagent_id, thread_id, run_id, parent_node_id, provider, driver,
             provider_instance_id, child_thread_id, status, started_at, completed_at,
             updated_at, payload_json)
            VALUES (
              \(sqlLiteral(id)), \(sqlLiteral(threadID)), 'run-parent', 'node-parent',
              \(sqlLiteral(provider)), \(sqlLiteral(provider)), \(sqlLiteral(provider)),
              \(sqlLiteral(childThreadID)), \(sqlLiteral(status)),
              \(sqlLiteral(isoString(startedAt))),
              \(completedAt.map { sqlLiteral(isoString($0)) } ?? "NULL"),
              \(sqlLiteral(isoString(completedAt ?? startedAt))),
              \(sqlLiteral(payload))
            );
            """
        )
    }
}
