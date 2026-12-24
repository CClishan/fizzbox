import Foundation
import SQLite3
import Testing
@testable import FizzBoxCore

@Suite("Antigravity Orca discovery")
struct AntigravityOrcaDiscoveryTests {
    @Test func scansPrimaryCLIAndNestedOrcaSessionDatabases() throws {
        let root = try TempDirectory()
        let now = testNoon()
        let primary = root.file("primary.db")
        let cli = root.file("cli.db")
        let sessions = root.file("agy-sessions")
        let slot = sessions.appendingPathComponent("slot-a", isDirectory: true)
        let nested = slot.appendingPathComponent("antigravity-acp", isDirectory: true)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)

        try writeConversationDB(at: primary, id: "primary-1", title: "Primary", now: now)
        try writeConversationDB(at: cli, id: "cli-1", title: "CLI", now: now)
        try writeConversationDB(
            at: slot.appendingPathComponent("conversation_summaries.db"),
            id: "slot-1",
            title: "Slot",
            now: now
        )
        try writeConversationDB(
            at: nested.appendingPathComponent("conversation_summaries.db"),
            id: "nested-1",
            title: "Nested",
            now: now,
            agentName: "Reviewer"
        )

        let collector = AntigravityCollector(
            dbPath: primary.path,
            additionalDBPaths: [cli.path],
            sessionDirectories: [sessions.path]
        )
        let result = collector.collect(now: now)
        let ids = Set(result.sessions.map(\.id))
        #expect(ids == [
            "antigravity-primary-1",
            "antigravity-cli-1",
            "antigravity-slot-1",
            "antigravity-nested-1"
        ])
        #expect(result.activeSessionsToday == 4)

        let nestedSession = try #require(result.sessions.first { $0.id == "antigravity-nested-1" })
        #expect(nestedSession.targetBundleID == AntigravityCollector.orcaBundleID)
        #expect(nestedSession.projectName == "Reviewer")

        let primarySession = try #require(result.sessions.first { $0.id == "antigravity-primary-1" })
        #expect(primarySession.targetBundleID == AgentKind.antigravity.defaultBundleID)
        #expect(primarySession.projectName == nil)
    }

    @Test func dbPathOnlyInitDoesNotScanHostDefaults() throws {
        let database = try TempSQLite()
        try writeConversationSchema(database)
        let collector = AntigravityCollector(dbPath: database.url.path)
        #expect(collector.additionalDBPaths.isEmpty)
        #expect(collector.sessionDirectories.isEmpty)
        #expect(collector.collect(now: testNoon()).sessions.isEmpty)
    }

    @Test func deduplicatesSymlinkedDatabasesAndConversationIDs() throws {
        let root = try TempDirectory()
        let now = testNoon()
        let real = root.file("real.db")
        let link = root.file("link.db")
        try writeConversationDB(
            at: real,
            id: "shared",
            title: "Shared",
            now: now,
            status: "WAITING_FOR_USER",
            preview: "Need a decision"
        )
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: real.path)

        let other = root.file("other.db")
        try writeConversationDB(
            at: other,
            id: "shared",
            title: "Older copy",
            now: now.addingTimeInterval(-30),
            status: "CASCADE_RUN_STATUS_IDLE"
        )

        let collector = AntigravityCollector(
            dbPath: real.path,
            additionalDBPaths: [link.path, other.path]
        )
        let result = collector.collect(now: now)
        #expect(result.sessions.count == 1)
        let session = try #require(result.sessions.first)
        #expect(session.id == "antigravity-shared")
        #expect(session.status == .yourTurn)
        #expect(session.title == "Shared")
        #expect(result.activeSessionsToday == 1)
        #expect(result.askedYouCount == 1)
        #expect(result.completedCount == 0)
    }

    @Test func discoversNewSlotsAndDropsRemovedOnes() throws {
        let root = try TempDirectory()
        let now = testNoon()
        let sessions = root.file("agy-sessions")
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        let collector = AntigravityCollector(
            dbPath: root.file("missing-primary.db").path,
            sessionDirectories: [sessions.path]
        )
        #expect(collector.collect(now: now).sessions.isEmpty)

        let slot = sessions.appendingPathComponent("slot-b", isDirectory: true)
        try FileManager.default.createDirectory(at: slot, withIntermediateDirectories: true)
        try writeConversationDB(
            at: slot.appendingPathComponent("conversation_summaries.db"),
            id: "late-1",
            title: "Late",
            now: now
        )
        let appeared = collector.collect(now: now)
        #expect(appeared.sessions.map(\.id) == ["antigravity-late-1"])

        try FileManager.default.removeItem(at: slot)
        #expect(collector.collect(now: now).sessions.isEmpty)
    }

    @Test func mapsNeedsYouQuestionErrorAndBusyIdle() throws {
        let root = try TempDirectory()
        let now = testNoon()
        let database = root.file("status.db")
        try writeConversationSchema(at: database, includePreview: true, includeAgentName: true)
        try execute(
            at: database,
            """
            INSERT INTO conversation_summaries (
              conversation_id, title, status, not_fully_idle, last_modified_time,
              workspace_uris, killed, preview, agent_name
            ) VALUES
            ('needs', 'Needs', 'WAITING_FOR_USER', 0, \(sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-20)))),
             NULL, 0, 'Approve deploy?', 'Ops'),
            ('also-needs', 'Also', 'NEEDS_YOU', 1, \(sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-20)))),
             NULL, 0, 'Please confirm', NULL),
            ('question', 'Question', 'QUESTION', 0, \(sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-20)))),
             NULL, 0, 'Which color?', NULL),
            ('input', 'Input', 'USER_INPUT', 0, \(sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-20)))),
             NULL, 0, 'Type a name', NULL),
            ('failed', 'Failed', 'FAILED', 0, \(sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-20)))),
             NULL, 0, 'Unit tests failed', NULL),
            ('error', 'Error', 'ERROR', 0, \(sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-20)))),
             NULL, 0, 'Crashed hard', NULL),
            ('busy-idle', 'Busy idle', 'CASCADE_RUN_STATUS_IDLE', 1,
             \(sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-20)))), NULL, 0, NULL, NULL);
            """
        )

        let sessions = root.file("agy-sessions")
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        let orcaDB = sessions.appendingPathComponent("conversation_summaries.db")
        try writeConversationDB(
            at: orcaDB,
            id: "orca-needs",
            title: "Orca card",
            now: now,
            status: "NEEDS_YOU",
            preview: "Orca needs you"
        )

        let collector = AntigravityCollector(
            dbPath: database.path,
            sessionDirectories: [sessions.path]
        )
        let result = collector.collect(now: now)
        let byID = Dictionary(uniqueKeysWithValues: result.sessions.map { ($0.id, $0) })

        #expect(byID["antigravity-needs"]?.status == .yourTurn)
        #expect(byID["antigravity-needs"]?.promptSummary == "Approve deploy?")
        #expect(byID["antigravity-also-needs"]?.status == .yourTurn)
        #expect(byID["antigravity-question"]?.status == .overToYou)
        #expect(byID["antigravity-question"]?.promptSummary == "Which color?")
        #expect(byID["antigravity-input"]?.status == .overToYou)
        #expect(byID["antigravity-failed"]?.status == .checkIn)
        #expect(byID["antigravity-failed"]?.promptSummary == "Unit tests failed")
        #expect(byID["antigravity-error"]?.status == .checkIn)
        #expect(byID["antigravity-busy-idle"]?.status == .onIt)
        #expect(byID["antigravity-orca-needs"]?.status == .yourTurn)
        #expect(byID["antigravity-orca-needs"]?.targetBundleID == "com.stablyai.orca")
        #expect(byID["antigravity-orca-needs"]?.projectName == "Orca")
        #expect(result.askedYouCount == 5)
    }
}

@Suite("Orca ingest and hooks")
@MainActor
struct OrcaIngestTests {
    @Test func decoderReadsOrcaBotAliasesAndNestedItem() throws {
        let topLevel = try JSONSerialization.data(withJSONObject: [
            "agent": "orca",
            "event": "needs_you",
            "bot_id": "bot-1",
            "bot_name": "Reviewer",
            "reason": "Ship it?",
            "target_bundle_id": "com.stablyai.orca"
        ])
        let decoded = HookEventDecoder.decode(data: topLevel, queryAgent: nil, queryEvent: nil)
        #expect(decoded.sessionId == "bot-1")
        #expect(decoded.agent == "orca")
        #expect(decoded.event == "needs_you")
        #expect(decoded.title == "Reviewer")
        #expect(decoded.projectName == nil)
        #expect(decoded.promptSummary == "Ship it?")
        #expect(decoded.targetBundleId == "com.stablyai.orca")

        let withTitle = try JSONSerialization.data(withJSONObject: [
            "agent": "orca",
            "event": "item.needs_you",
            "bot_id": "bot-1b",
            "bot_name": "Reviewer",
            "title": "Deploy staging",
            "reason": "Ship it?"
        ])
        let decodedWithTitle = HookEventDecoder.decode(data: withTitle, queryAgent: nil, queryEvent: nil)
        #expect(decodedWithTitle.title == "Deploy staging")
        #expect(decodedWithTitle.projectName == "Reviewer")

        let nested = try JSONSerialization.data(withJSONObject: [
            "item": [
                "event": "needs_you",
                "bot_id": "bot-2",
                "bot_name": "Planner",
                "reason": "Pick a plan"
            ]
        ])
        let nestedDecoded = HookEventDecoder.decode(data: nested, queryAgent: "orca", queryEvent: nil)
        #expect(nestedDecoded.sessionId == "bot-2")
        #expect(nestedDecoded.event == "needs_you")
        #expect(nestedDecoded.agent == "orca")
        #expect(nestedDecoded.promptSummary == "Pick a plan")
        #expect(nestedDecoded.title == "Planner")
    }

    @Test func handleIngestMapsOrcaNeedsYouAndAgyAgent() throws {
        let store = makeStore()
        store.handleIngest(
            IngestEvent(
                sessionId: "bot-1",
                agent: "orca",
                event: "needs_you",
                title: "Reviewer",
                promptSummary: "Approve?",
                targetBundleId: "com.stablyai.orca"
            )
        )
        let orca = try #require(store.snapshot.sessions.first { $0.id == "hook-generic-bot-1" })
        #expect(orca.status == .yourTurn)
        #expect(orca.agent == .generic)
        #expect(orca.projectName == "Orca")
        #expect(orca.targetBundleID == "com.stablyai.orca")
        #expect(orca.promptSummary == "Approve?")

        store.handleIngest(
            IngestEvent(
                sessionId: "bot-1",
                agent: "orca",
                event: "item.needs_you.resolved"
            )
        )
        #expect(store.snapshot.sessions.first { $0.id == "hook-generic-bot-1" }?.status == .allSet)

        store.handleIngest(
            IngestEvent(
                sessionId: "agy-1",
                agent: "agy",
                status: "needs_you",
                promptSummary: "Need input"
            )
        )
        let agy = try #require(store.snapshot.sessions.first { $0.id == "hook-antigravity-agy-1" })
        #expect(agy.agent == .antigravity)
        #expect(agy.status == .yourTurn)
        #expect(agy.targetBundleID == AgentKind.antigravity.defaultBundleID)
    }

    @Test func prefersHookSessionOverAntigravityLocalForSameConversation() throws {
        let root = try TempDirectory()
        let now = Date()
        let database = root.file("conversation_summaries.db")
        try writeConversationDB(
            at: database,
            id: "shared-conv",
            title: "Polled",
            now: now,
            status: "CASCADE_RUN_STATUS_RUNNING"
        )
        let store = makeStore(
            antigravity: AntigravityCollector(dbPath: database.path)
        )
        let collected = AntigravityCollector(dbPath: database.path).collect(now: now)
        store.applyCollection(
            CollectionBatch(sessions: collected.sessions),
            now: now
        )
        #expect(store.snapshot.sessions.contains { $0.id == "antigravity-shared-conv" })

        store.handleIngest(
            IngestEvent(
                sessionId: "shared-conv",
                agent: "agy",
                event: "needs_you",
                promptSummary: "Orca needs you",
                targetBundleId: "com.stablyai.orca"
            )
        )
        #expect(!store.snapshot.sessions.contains { $0.id == "antigravity-shared-conv" })
        let hook = try #require(store.snapshot.sessions.first { $0.id == "hook-antigravity-shared-conv" })
        #expect(hook.status == .yourTurn)
        #expect(hook.promptSummary == "Orca needs you")
        #expect(hook.targetBundleID == "com.stablyai.orca")
        #expect(hook.source == .customHTTP)

        // When the hook resolves and the local DB resumes a newer turn, local DB takes over without duplicates.
        let resolvedAt = now.addingTimeInterval(5)
        store.handleIngest(
            IngestEvent(
                sessionId: "shared-conv",
                agent: "agy",
                event: "item.needs_you.resolved",
                timestamp: resolvedAt
            )
        )
        #expect(store.snapshot.sessions.first { $0.id == "hook-antigravity-shared-conv" }?.status == .allSet)

        let resumedAt = now.addingTimeInterval(20)
        let resumedLocal = AgentSession(
            id: "antigravity-shared-conv",
            agent: .antigravity,
            source: .antigravityLocal,
            status: .onIt,
            title: "Resumed",
            startedAt: resumedAt,
            updatedAt: resumedAt
        )
        store.applyCollection(CollectionBatch(sessions: [resumedLocal]), now: resumedAt)
        #expect(store.snapshot.sessions.count == 1)
        #expect(store.snapshot.sessions.first?.id == "antigravity-shared-conv")
        #expect(store.snapshot.sessions.first?.status == .onIt)
    }

    @Test func hookInstallerDetectsOrcaSessionsAndLegacyStatusDecodes() throws {
        let root = try TempDirectory()
        let sessions = root.file("agy-sessions")
        let slot = sessions.appendingPathComponent("slot-c", isDirectory: true)
        try FileManager.default.createDirectory(at: slot, withIntermediateDirectories: true)
        try writeConversationDB(
            at: slot.appendingPathComponent("conversation_summaries.db"),
            id: "detected",
            title: "Detected",
            now: testNoon()
        )

        let installer = HookInstaller(
            claudeSettingsPath: root.file("claude.json").path,
            cursorHooksPath: root.file("cursor.json").path,
            hookScriptPath: root.file("hook.sh").path,
            t3DBPath: root.file("t3.sqlite").path,
            codexDBPath: root.file("codex.sqlite").path,
            antigravityDBPath: root.file("missing-antigravity.db").path,
            orcaSessionDirectories: [sessions.path]
        )
        let status = installer.detectStatus()
        #expect(status.orcaSessionsFound)
        #expect(status.antigravityDatabaseFound)

        let isolated = HookInstaller(
            claudeSettingsPath: root.file("claude.json").path,
            cursorHooksPath: root.file("cursor.json").path,
            hookScriptPath: root.file("hook.sh").path,
            t3DBPath: root.file("t3.sqlite").path,
            codexDBPath: root.file("codex.sqlite").path,
            antigravityDBPath: root.file("missing-antigravity.db").path
        )
        #expect(!isolated.detectStatus().orcaSessionsFound)
        #expect(!isolated.detectStatus().antigravityDatabaseFound)

        let legacy = Data(
            """
            {
              "claudeInstalled": true,
              "cursorInstalled": false,
              "t3DatabaseFound": true,
              "codexDatabaseFound": false,
              "antigravityDatabaseFound": true
            }
            """.utf8
        )
        let decoded = try JSONDecoder().decode(HookStatus.self, from: legacy)
        #expect(decoded.claudeInstalled)
        #expect(decoded.antigravityDatabaseFound)
        #expect(!decoded.orcaSessionsFound)
    }

    private func makeStore(
        antigravity: AntigravityCollector = AntigravityCollector(dbPath: "/tmp/fizzbox-missing-antigravity.sqlite")
    ) -> FizzBoxStore {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("fizzbox-orca-\(UUID().uuidString)")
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
            hookStatus: HookStatus(lastMessage: "orca-test"),
            t3Collector: T3CodeCollector(dbPath: "\(base)/missing-t3.sqlite"),
            codexCollector: CodexCollector(dbPath: "\(base)/missing-codex.sqlite"),
            antigravityCollector: antigravity,
            hookInstaller: installer,
            defaults: UserDefaults(suiteName: "fizzbox.orca.\(UUID().uuidString)") ?? .standard,
            loadPersistedState: false,
            preferredPort: 0,
            pollInterval: 10
        )
    }
}

private func writeConversationDB(
    at url: URL,
    id: String,
    title: String,
    now: Date,
    status: String = "CASCADE_RUN_STATUS_IDLE",
    notFullyIdle: Int = 0,
    preview: String? = nil,
    agentName: String? = nil
) throws {
    try writeConversationSchema(
        at: url,
        includePreview: preview != nil,
        includeAgentName: agentName != nil
    )
    var columns = [
        "conversation_id", "title", "status", "not_fully_idle",
        "last_modified_time", "workspace_uris", "killed"
    ]
    var values = [
        sqlLiteral(id),
        sqlLiteral(title),
        sqlLiteral(status),
        String(notFullyIdle),
        sqlLiteral(sqliteTimestamp(now.addingTimeInterval(-15))),
        "NULL",
        "0"
    ]
    if let preview {
        columns.append("preview")
        values.append(sqlLiteral(preview))
    }
    if let agentName {
        columns.append("agent_name")
        values.append(sqlLiteral(agentName))
    }
    try execute(
        at: url,
        "INSERT INTO conversation_summaries (\(columns.joined(separator: ", "))) VALUES (\(values.joined(separator: ", ")));"
    )
}

private func writeConversationSchema(_ database: TempSQLite) throws {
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
}

private func writeConversationSchema(
    at url: URL,
    includePreview: Bool,
    includeAgentName: Bool
) throws {
    try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )
    var sql = """
        CREATE TABLE conversation_summaries (
          conversation_id TEXT PRIMARY KEY,
          title TEXT,
          status TEXT,
          not_fully_idle INTEGER,
          last_modified_time TEXT,
          workspace_uris TEXT,
          killed INTEGER
        """
    if includePreview {
        sql += ", preview TEXT"
    }
    if includeAgentName {
        sql += ", agent_name TEXT"
    }
    sql += ");"
    try execute(at: url, sql)
}

private func execute(at url: URL, _ sql: String) throws {
    var database: OpaquePointer?
    let result = sqlite3_open_v2(
        url.path,
        &database,
        SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE,
        nil
    )
    guard result == SQLITE_OK, let database else {
        throw TestDatabaseError(message: "Unable to open \(url.path)")
    }
    defer { sqlite3_close(database) }
    var errorMessage: UnsafeMutablePointer<CChar>?
    let exec = sqlite3_exec(database, sql, nil, nil, &errorMessage)
    guard exec == SQLITE_OK else {
        let message = errorMessage.map { String(cString: $0) } ?? "Unknown SQLite error."
        sqlite3_free(errorMessage)
        throw TestDatabaseError(message: message)
    }
}

private func sqliteTimestamp(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "y" + "yyy-MM-dd HH:mm:ss.SSSSSSxxxxx"
    return formatter.string(from: date)
}
