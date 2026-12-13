import Foundation
import Testing
@testable import FizzBoxCore

@Suite("UsageTelemetryTests")
struct UsageTelemetryTests {
    @Test func codexTelemetryReadsThreadsAndLiveRateLimits() throws {
        let now = testNoon()
        let database = try TempSQLite()
        try database.execute(
            """
            CREATE TABLE threads (
                id TEXT PRIMARY KEY,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL,
                tokens_used INTEGER NOT NULL DEFAULT 0,
                model TEXT,
                model_provider TEXT
            );
            """
        )
        let calendar = Calendar.current
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: now))
        let tenDaysAgo = try #require(calendar.date(byAdding: .day, value: -10, to: now))
        let hundredDaysAgo = try #require(calendar.date(byAdding: .day, value: -100, to: now))
        try insertThread(database, id: "t-today", date: now, tokens: 1_000)
        try insertThread(database, id: "t-yesterday", date: yesterday, tokens: 2_000)
        try insertThread(database, id: "t-ten", date: tenDaysAgo, tokens: 3_000)
        try insertThread(database, id: "t-hundred", date: hundredDaysAgo, tokens: 4_000)

        let sessions = try TempDirectory()
        let rollout = sessions.url
            .appendingPathComponent("2026/12/06", isDirectory: true)
            .appendingPathComponent("rollout-test.jsonl")
        try FileManager.default.createDirectory(
            at: rollout.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let primaryReset = Int64(now.addingTimeInterval(3 * 3_600).timeIntervalSince1970)
        let secondaryReset = Int64(now.addingTimeInterval(4 * 86_400 + 4 * 3_600).timeIntervalSince1970)
        let line = """
        {"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"total_tokens":1000}},"rate_limits":{"limit_id":"codex","primary":{"used_percent":24.0,"window_minutes":300,"resets_at":\(primaryReset)},"secondary":{"used_percent":76.0,"window_minutes":10080,"resets_at":\(secondaryReset)},"credits":{"has_credits":true,"unlimited":false,"balance":"18.40"},"plan_type":"pro"}}}
        """
        try line.write(to: rollout, atomically: true, encoding: .utf8)

        let collector = makeCollector(
            codexDB: database.url.path,
            sessions: sessions.url.path
        )
        let snapshot = collector.collect(now: now)

        let codex = try #require(snapshot.providers.first { $0.provider == .codex })
        #expect(snapshot.isDemoData == false)
        #expect(codex.isDetected)
        #expect(codex.isPrimary)
        #expect(codex.planLabel == "Pro 200")
        #expect(codex.hasLiveQuota)
        #expect(codex.dayTokens == 1_000)
        #expect(codex.weekTokens == 3_000)
        #expect(codex.monthTokens == 6_000)
        #expect(codex.yearTokens == 10_000)
        #expect(codex.totalTokens == 10_000)
        #expect(codex.latestTokens == 1_000)
        #expect(codex.estimatedCost30dUSD > 0)
        #expect(codex.balanceAmount == 18.40)
        #expect(codex.balanceCurrency == "USD")
        #expect(snapshot.totals.day == 1_000)
        #expect(snapshot.totals.allTime == 10_000)

        let primary = try #require(codex.windows.first { $0.label == "5h" })
        #expect(primary.usedPercent == 24)
        #expect(primary.remainingPercent == 76)
        #expect(primary.isPrimaryWindow)
        let primaryDate = try #require(primary.resetsAt)
        #expect(abs(primaryDate.timeIntervalSince1970 - Double(primaryReset)) < 1)

        let secondary = try #require(codex.windows.first { $0.label == "Weekly" })
        #expect(secondary.usedPercent == 76)
        #expect(secondary.remainingPercent == 24)
        let secondaryDate = try #require(secondary.resetsAt)
        #expect(abs(secondaryDate.timeIntervalSince1970 - Double(secondaryReset)) < 1)
    }

    @Test func codexWithoutRateLimitsFallsBackToLocalActivity() throws {
        let now = testNoon()
        let database = try TempSQLite()
        try database.execute(
            """
            CREATE TABLE threads (
                id TEXT PRIMARY KEY,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL,
                tokens_used INTEGER NOT NULL DEFAULT 0,
                model TEXT,
                model_provider TEXT
            );
            """
        )
        try insertThread(database, id: "t1", date: now, tokens: 2_400_000)

        let collector = makeCollector(codexDB: database.url.path)
        let snapshot = collector.collect(now: now)
        let codex = try #require(snapshot.providers.first { $0.provider == .codex })
        #expect(codex.hasLiveQuota == false)
        #expect(codex.planLabel != nil)
        #expect(codex.windows.first?.label == "5h")
        #expect(codex.windows.first?.usedText == UsageFormatter.compactTokens(2_400_000))
    }

    @Test func claudeProjectsDeduplicateAndCacheBetweenCollections() throws {
        let now = testNoon()
        let projects = try TempDirectory()
        let directory = projects.url.appendingPathComponent("-Users-tester-project", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("session.jsonl")
        let first = isoString(now.addingTimeInterval(-600))
        let second = isoString(now.addingTimeInterval(-300))
        let lines = [
            """
            {"type":"assistant","timestamp":"\(first)","message":{"id":"msg_1","model":"claude-sonnet-4-5","usage":{"input_tokens":1000,"output_tokens":200,"cache_read_input_tokens":50000,"cache_creation_input_tokens":1000}}}
            """,
            """
            {"type":"assistant","timestamp":"\(first)","message":{"id":"msg_1","model":"claude-sonnet-4-5","usage":{"input_tokens":1000,"output_tokens":200,"cache_read_input_tokens":50000,"cache_creation_input_tokens":1000}}}
            """,
            """
            {"type":"assistant","timestamp":"\(second)","message":{"id":"msg_2","model":"claude-sonnet-4-5","usage":{"input_tokens":100,"output_tokens":50,"cache_read_input_tokens":100000,"cache_creation_input_tokens":0}}}
            """
        ]
        try lines.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)

        let collector = makeCollector(claude: projects.url.path)
        let snapshot = collector.collect(now: now)
        let claude = try #require(snapshot.providers.first { $0.provider == .claudeCode })
        #expect(claude.isDetected)
        #expect(claude.dayTokens == 152_350)
        #expect(claude.totalTokens == 152_350)
        #expect(abs(claude.estimatedCost30dUSD - 0.0558) < 1e-9)
        #expect(abs(claude.estimatedCostLatestUSD - 0.03105) < 1e-9)

        let start = ContinuousClock.now
        _ = collector.collect(now: now)
        let elapsed = ContinuousClock.now - start
        print("claude incremental collect: \(elapsed)")
        #expect(elapsed < .milliseconds(5))
    }

    @Test func claudeCacheInvalidatesWhenFileChanges() throws {
        let now = testNoon()
        let projects = try TempDirectory()
        let file = projects.url.appendingPathComponent("session.jsonl")
        let firstLine = """
        {"type":"assistant","timestamp":"\(isoString(now))","message":{"id":"msg_a","model":"claude-haiku-4-5","usage":{"input_tokens":500,"output_tokens":100,"cache_read_input_tokens":0,"cache_creation_input_tokens":0}}}
        """
        try firstLine.write(to: file, atomically: true, encoding: .utf8)
        let collector = makeCollector(claude: projects.url.path)
        #expect(collector.collect(now: now).totals.allTime == 600)

        let secondLine = """
        {"type":"assistant","timestamp":"\(isoString(now))","message":{"id":"msg_b","model":"claude-haiku-4-5","usage":{"input_tokens":250,"output_tokens":50,"cache_read_input_tokens":0,"cache_creation_input_tokens":0}}}
        """
        try (firstLine + "\n" + secondLine).write(to: file, atomically: true, encoding: .utf8)
        #expect(collector.collect(now: now).totals.allTime == 900)
    }

    @Test func t3TurnsSplitAntigravityModelsAndFillHeatmap() throws {
        let now = testNoon()
        let database = try TempSQLite()
        try database.execute(
            """
            CREATE TABLE orchestration_v2_projection_provider_sessions (
                provider_session_id TEXT PRIMARY KEY,
                thread_id TEXT,
                provider TEXT NOT NULL,
                status TEXT NOT NULL,
                model TEXT,
                updated_at TEXT NOT NULL,
                payload_json TEXT NOT NULL
            );
            """
        )
        try database.execute(
            """
            CREATE TABLE orchestration_v2_projection_provider_turns (
                provider_turn_id TEXT PRIMARY KEY,
                thread_id TEXT NOT NULL,
                provider_thread_id TEXT NOT NULL,
                node_id TEXT NOT NULL,
                run_attempt_id TEXT,
                ordinal INTEGER NOT NULL,
                status TEXT NOT NULL,
                started_at TEXT,
                completed_at TEXT,
                payload_json TEXT NOT NULL
            );
            """
        )
        let sessionGemini = """
        {"driver":"antigravity","model":"gemini-pro-orchestrator-neon","status":"stopped"}
        """
        let sessionClaude = """
        {"driver":"antigravity","model":"claude-sonnet-4-5","status":"stopped"}
        """
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_provider_sessions
            (provider_session_id, thread_id, provider, status, model, updated_at, payload_json)
            VALUES
            ('s1', 'thread-gemini', 'antigravity', 'stopped', NULL, '\(isoString(now))', \(sqlLiteral(sessionGemini)));
            """
        )
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_provider_sessions
            (provider_session_id, thread_id, provider, status, model, updated_at, payload_json)
            VALUES
            ('s2', 'thread-claude', 'antigravity', 'stopped', NULL, '\(isoString(now))', \(sqlLiteral(sessionClaude)));
            """
        )
        let geminiTurn = """
        {"turnTokenUsage":{"inputTokens":1000,"cachedInputTokens":400,"cacheCreationTokens":0,"outputTokens":100},"nativeTurnRef":{"driver":"antigravity"}}
        """
        let claudeTurn = """
        {"turnTokenUsage":{"inputTokens":2000,"cachedInputTokens":0,"cacheCreationTokens":0,"outputTokens":200},"nativeTurnRef":{"driver":"antigravity"}}
        """
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_provider_turns
            (provider_turn_id, thread_id, provider_thread_id, node_id, ordinal, status, started_at, completed_at, payload_json)
            VALUES
            ('turn-1', 'thread-gemini', 'pt-1', 'node-1', 1, 'completed', '\(isoString(now.addingTimeInterval(-120)))', '\(isoString(now))', \(sqlLiteral(geminiTurn)));
            """
        )
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_provider_turns
            (provider_turn_id, thread_id, provider_thread_id, node_id, ordinal, status, started_at, completed_at, payload_json)
            VALUES
            ('turn-2', 'thread-claude', 'pt-2', 'node-2', 1, 'completed', '\(isoString(now.addingTimeInterval(-60)))', '\(isoString(now))', \(sqlLiteral(claudeTurn)));
            """
        )

        let collector = makeCollector(t3: database.url.path)
        let snapshot = collector.collect(now: now)
        let antigravity = try #require(snapshot.providers.first { $0.provider == .antigravity })
        #expect(antigravity.isDetected)
        #expect(antigravity.dayTokens == 3_300)
        #expect(antigravity.monthTokens == 3_300)
        #expect(antigravity.totalTokens == 3_300)
        #expect(antigravity.hasLiveQuota == false)
        #expect(antigravity.windows.count == 4)

        let gemini = try #require(antigravity.windows.first { $0.label == "Gemini" })
        #expect(gemini.usedText == "1.1K")
        let claude = try #require(antigravity.windows.first { $0.label == "Claude/GPT" })
        #expect(claude.usedText == "2.2K")
        #expect(antigravity.estimatedCost30dUSD > 0)

        let lastBucket = try #require(snapshot.dailyHeatmap.last)
        #expect(lastBucket.tokens == 3_300)
        #expect(snapshot.dailyHeatmap.count == 252)
        #expect(snapshot.dailyHeatmap.dropLast().allSatisfy { $0.tokens == 0 })
    }

    @Test func t3ClaudeTurnsDoNotDoubleCountLocalProjects() throws {
        let now = testNoon()
        let projects = try TempDirectory()
        let file = projects.url.appendingPathComponent("session.jsonl")
        try """
        {"type":"assistant","timestamp":"\(isoString(now))","message":{"id":"msg_1","model":"claude-sonnet-4-5","usage":{"input_tokens":1000,"output_tokens":100,"cache_read_input_tokens":0,"cache_creation_input_tokens":0}}}
        """.write(to: file, atomically: true, encoding: .utf8)

        let database = try TempSQLite()
        try database.execute(
            """
            CREATE TABLE orchestration_v2_projection_provider_sessions (
                provider_session_id TEXT PRIMARY KEY,
                thread_id TEXT,
                provider TEXT NOT NULL,
                status TEXT NOT NULL,
                model TEXT,
                updated_at TEXT NOT NULL,
                payload_json TEXT NOT NULL
            );
            """
        )
        try database.execute(
            """
            CREATE TABLE orchestration_v2_projection_provider_turns (
                provider_turn_id TEXT PRIMARY KEY,
                thread_id TEXT NOT NULL,
                provider_thread_id TEXT NOT NULL,
                node_id TEXT NOT NULL,
                run_attempt_id TEXT,
                ordinal INTEGER NOT NULL,
                status TEXT NOT NULL,
                started_at TEXT,
                completed_at TEXT,
                payload_json TEXT NOT NULL
            );
            """
        )
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_provider_sessions
            (provider_session_id, thread_id, provider, status, model, updated_at, payload_json)
            VALUES ('s1', 'thread-claude', 'claude', 'stopped', NULL, '\(isoString(now))', '{"model":"claude-sonnet-4-5"}');
            """
        )
        try database.execute(
            """
            INSERT INTO orchestration_v2_projection_provider_turns
            (provider_turn_id, thread_id, provider_thread_id, node_id, ordinal, status, started_at, completed_at, payload_json)
            VALUES ('turn-1', 'thread-claude', 'pt-1', 'node-1', 1, 'completed', '\(isoString(now))', '\(isoString(now))', '{"turnTokenUsage":{"inputTokens":500000,"outputTokens":50000}}');
            """
        )

        let collector = makeCollector(claude: projects.url.path, t3: database.url.path)
        let snapshot = collector.collect(now: now)
        let claude = try #require(snapshot.providers.first { $0.provider == .claudeCode })
        #expect(claude.totalTokens == 1_100)
    }

    @Test func demoSnapshotSharesAndFormattersBehave() throws {
        let now = testNoon()
        let demo = UsageDashboardSnapshot.demo(now: now)
        #expect(demo.isDemoData)
        #expect(demo.providers.count == 6)
        #expect(demo.dailyHeatmap.count == 252)
        #expect(demo.providers.first { $0.provider == .codex }?.isPrimary == true)
        #expect(demo.providers.first { $0.provider == .codex }?.latestTokens == 12_800_000)
        #expect(demo.providers.first { $0.provider == .codex }?.estimatedCost30dUSD == 1_951)
        #expect(demo.providers.first { $0.provider == .codex }?.balanceAmount == 18.40)
        #expect(demo.providers.first { $0.provider == .deepseek }?.balanceCurrency == "CNY")

        for range in UsageTimeRange.allCases {
            let shares = demo.sourceShares(for: range)
            #expect(shares.count == 6)
            let percentSum = shares.reduce(0) { $0 + $1.sharePercent }
            #expect(abs(percentSum - 100) < 0.001)
            #expect(shares.reduce(Int64(0)) { $0 + $1.tokens } == demo.totalTokens(for: range))
            #expect(shares.map(\.tokens) == shares.map(\.tokens).sorted(by: >))
        }

        #expect(UsageFormatter.compactTokens(0) == "0")
        #expect(UsageFormatter.compactTokens(840) == "840")
        #expect(UsageFormatter.compactTokens(12_400) == "12.4K")
        #expect(UsageFormatter.compactTokens(26_200_000) == "26.2M")
        #expect(UsageFormatter.compactTokens(5_400_000_000) == "5.4B")
        #expect(UsageFormatter.compactTokens(-1_200) == "-1.2K")

        #expect(UsageFormatter.currency(1_951) == "$1,951")
        #expect(UsageFormatter.currency(76.8) == "$76.80")
        #expect(UsageFormatter.currency(68.40, code: "CNY") == "¥68.40")
        #expect(UsageFormatter.currency(68.40, code: "EUR") == "68.40 EUR")
        #expect(UsageFormatter.currency(0) == "$0")

        #expect(UsageFormatter.resetCountdown(from: now, to: now.addingTimeInterval(4 * 86_400 + 4 * 3_600)) == "4d 4h")
        #expect(UsageFormatter.resetCountdown(from: now, to: now.addingTimeInterval(3_600 + 8 * 60)) == "1h 8m")
        #expect(UsageFormatter.resetCountdown(from: now, to: now.addingTimeInterval(42 * 60)) == "42m")
        #expect(UsageFormatter.resetCountdown(from: now, to: now.addingTimeInterval(-30)) == "soon")
        #expect(UsageFormatter.resetCountdown(from: now, to: nil) == nil)
    }

    @Test func emptyTelemetryReturnsNoFabricatedProviders() throws {
        let collector = makeCollector()
        let snapshot = collector.collect(now: testNoon())
        #expect(snapshot.providers.isEmpty)
        #expect(snapshot.totals == TokenPeriodTotals())
        #expect(snapshot.dailyHeatmap.count == 252)
        #expect(snapshot.dailyHeatmap.allSatisfy { $0.tokens == 0 })
    }

    @Test func legacyPreferencesDecodeWithoutCubeOverlay() throws {
        let legacyJSON = #"""
        {
          "workTheme": "fireflies",
          "idleTheme": "garden",
          "bezelStyle": "ceramicWhite",
          "sizePreset": "large",
          "windowLevel": "desktop",
          "alertCardStyle": "fullOrange",
          "heroIndicatorStyle": "octopus",
          "autoRotateSessions": false,
          "snapToScreenEdges": false,
          "showPixelGridOverlay": false,
          "demoMode": false
        }
        """#
        let decoded = try JSONDecoder().decode(
            FizzBoxPreferences.self,
            from: Data(legacyJSON.utf8)
        )
        #expect(decoded.workTheme == .fireflies)
        #expect(decoded.cubeUsageOverlay == .none)

        var preferences = FizzBoxPreferences()
        preferences.cubeUsageOverlay = .tokenActivity
        let roundTrip = try JSONDecoder().decode(
            FizzBoxPreferences.self,
            from: try JSONEncoder().encode(preferences)
        )
        #expect(roundTrip.cubeUsageOverlay == .tokenActivity)
    }

    @Test func legacyPreferencesDecodeToChineseLanguage() throws {
        let legacyJSON = #"""
        {
          "workTheme": "fireflies",
          "idleTheme": "garden",
          "bezelStyle": "nativeGlass",
          "sizePreset": "classic",
          "demoMode": false
        }
        """#
        let decoded = try JSONDecoder().decode(
            FizzBoxPreferences.self,
            from: Data(legacyJSON.utf8)
        )
        #expect(decoded.language == .zhHans)

        let encoded = try JSONEncoder().encode(FizzBoxPreferences(language: .en))
        let roundTrip = try JSONDecoder().decode(FizzBoxPreferences.self, from: encoded)
        #expect(roundTrip.language == .en)
    }

    @Test @MainActor func storeTogglesLanguagePreference() throws {
        let store = try makeStore()
        #expect(store.preferences.language == .zhHans)
        store.toggleLanguage()
        #expect(store.preferences.language == .en)
        store.toggleLanguage()
        #expect(store.preferences.language == .zhHans)
    }

    @Test func bilingualTitlesAreNonEmptyAndDistinct() {
        for item in WorkScreenTheme.allCases {
            #expect(!item.title(in: .zhHans).isEmpty)
            #expect(!item.title(in: .en).isEmpty)
            #expect(item.title(in: .zhHans) != item.title(in: .en))
        }
        for item in IdleScreenTheme.allCases {
            #expect(item.title(in: .zhHans) != item.title(in: .en))
        }
        for item in BezelStyle.allCases {
            #expect(item.title(in: .zhHans) != item.title(in: .en))
        }
        for item in CubeSizePreset.allCases {
            #expect(item.title(in: .zhHans) != item.title(in: .en))
        }
        for item in WindowLevelMode.allCases {
            #expect(item.title(in: .zhHans) != item.title(in: .en))
        }
        for item in AlertCardStyle.allCases {
            #expect(item.title(in: .zhHans) != item.title(in: .en))
        }
        for item in HeroIndicatorStyle.allCases {
            #expect(item.title(in: .zhHans) != item.title(in: .en))
        }
        for item in OctopusColorPalette.allCases {
            #expect(item.title(in: .zhHans) != item.title(in: .en))
        }
        for item in CloudColorPalette.allCases {
            #expect(item.title(in: .zhHans) != item.title(in: .en))
        }
        for item in CubeUsageOverlayMode.allCases {
            #expect(!item.title(in: .en).isEmpty)
            #expect(item.title(in: .zhHans) != item.title(in: .en))
        }
        for item in AgentStatus.allCases {
            #expect(!item.label(in: .en).isEmpty)
            #expect(item.label(in: .zhHans) != item.label(in: .en))
        }
        for item in DemoPreset.allCases {
            #expect(!item.title(in: .en).isEmpty)
            #expect(!item.title(in: .zhHans).isEmpty)
        }
        #expect(Set(DemoPreset.allCases.map { $0.title(in: .en) }).count == DemoPreset.allCases.count)
        #expect(DemoPreset.multiSession.title(in: .zhHans) != DemoPreset.multiSession.title(in: .en))
        #expect(DemoPreset.idle.title(in: .zhHans) != DemoPreset.idle.title(in: .en))
    }

    @Test func snapshotDecodesWithoutUsageKey() throws {
        let snapshot = FizzBoxSnapshot(pairingCode: "123456")
        let encoded = try JSONEncoder().encode(snapshot)
        var object = try #require(
            try JSONSerialization.jsonObject(with: encoded) as? [String: Any]
        )
        object.removeValue(forKey: "usage")
        let legacy = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(FizzBoxSnapshot.self, from: legacy)
        #expect(decoded.usage == nil)
        #expect(decoded.pairingCode == "123456")
    }

    @Test @MainActor func storeCyclesOverlayAndKeepsDisplayScreens() throws {
        let store = try makeStore()
        #expect(store.preferences.cubeUsageOverlay == .none)
        store.cycleCubeUsageOverlay()
        #expect(store.preferences.cubeUsageOverlay == .quotaRings)
        store.cycleCubeUsageOverlay()
        #expect(store.preferences.cubeUsageOverlay == .tokenActivity)
        store.cycleCubeUsageOverlay()
        #expect(store.preferences.cubeUsageOverlay == .none)

        store.setCubeUsageOverlay(.quotaRings)
        store.selectWorkTheme(.fireflies)
        #expect(store.preferences.cubeUsageOverlay == .none)
        store.setCubeUsageOverlay(.quotaRings)
        store.selectIdleTheme(.garden)
        #expect(store.preferences.cubeUsageOverlay == .none)

        store.selectWorkTheme(.glanceCard)
        store.applyCollection(
            CollectionBatch(
                sessions: [
                    AgentSession(
                        id: "s1",
                        agent: .claude,
                        source: .t3Code,
                        status: .onIt,
                        title: "s1",
                        startedAt: Date().addingTimeInterval(-60),
                        updatedAt: Date()
                    )
                ]
            )
        )
        var visited: [String] = ["work:\(store.preferences.workTheme.rawValue)"]
        for _ in 0..<10 {
            store.cycleDisplayScreen()
            if let idle = store.preferences.pinnedIdleTheme {
                visited.append("idle:\(idle.rawValue)")
            } else {
                visited.append("work:\(store.preferences.workTheme.rawValue)")
            }
        }
        #expect(visited == [
            "work:glanceCard",
            "work:agentWeather",
            "work:fireflies",
            "work:sokoban",
            "idle:clock",
            "idle:aquarium",
            "idle:garden",
            "idle:lavaLamp",
            "idle:matrixRain",
            "idle:sky",
            "work:glanceCard"
        ])

        store.setDemoPreset(.multiSession)
        #expect(store.snapshot.usage?.isDemoData == true)
        #expect(store.snapshot.usage?.providers.isEmpty == false)
    }

    private func makeCollector(
        codexDB: String? = nil,
        sessions: String? = nil,
        claude: String? = nil,
        t3: String? = nil
    ) -> UsageTelemetryCollector {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("fizzbox-missing-\(UUID().uuidString)", isDirectory: true)
            .path
        return UsageTelemetryCollector(
            codexDBPath: codexDB ?? "\(missing)/codex.sqlite",
            codexSessionsDir: sessions ?? "\(missing)/sessions",
            claudeProjectsDir: claude ?? "\(missing)/projects",
            t3DBPath: t3 ?? "\(missing)/t3.sqlite",
            cursorStateDBPath: "\(missing)/cursor.vscdb",
            antigravitySummariesDBPath: "\(missing)/antigravity.db"
        )
    }

    private func insertThread(
        _ database: TempSQLite,
        id: String,
        date: Date,
        tokens: Int64
    ) throws {
        try database.execute(
            """
            INSERT INTO threads (id, created_at, updated_at, tokens_used, model, model_provider)
            VALUES (\(sqlLiteral(id)), \(unixSeconds(date)), \(unixSeconds(date)), \(tokens), 'gpt-5', 'openai');
            """
        )
    }

    @MainActor
    private func makeStore() throws -> FizzBoxStore {
        let directory = try TempDirectory()
        let base = directory.url.path
        let installer = HookInstaller(
            claudeSettingsPath: "\(base)/claude.json",
            cursorHooksPath: "\(base)/cursor.json",
            hookScriptPath: "\(base)/hook.sh",
            t3DBPath: "\(base)/t3.sqlite",
            codexDBPath: "\(base)/codex.sqlite",
            antigravityDBPath: "\(base)/antigravity.sqlite"
        )
        let defaults = UserDefaults(suiteName: "fizzbox.usage.tests.\(UUID().uuidString)") ?? .standard
        return FizzBoxStore(
            snapshot: FizzBoxSnapshot(pairingCode: "123456"),
            preferences: FizzBoxPreferences(),
            hookStatus: HookStatus(lastMessage: "unit-test"),
            t3Collector: T3CodeCollector(dbPath: "\(base)/missing-t3.sqlite"),
            codexCollector: CodexCollector(dbPath: "\(base)/missing-codex.sqlite"),
            antigravityCollector: AntigravityCollector(dbPath: "\(base)/missing-antigravity.sqlite"),
            usageCollector: makeCollector(),
            hookInstaller: installer,
            systemMetrics: SystemMetrics(),
            defaults: defaults,
            loadPersistedState: false,
            preferredPort: 0,
            pollInterval: 10
        )
    }
}
