import Foundation
import Testing
@testable import FizzBoxCore

@Suite("StoreMergeAndTimeoutTests")
@MainActor
struct StoreMergeAndTimeoutTests {
    @Test func sortsByPriorityThenUpdatedTime() {
        let store = makeStore()
        let now = Date()
        let onIt = session(id: "on-it", status: .onIt, updatedAt: now)
        let allSet = session(id: "all-set", status: .allSet, updatedAt: now)
        let yourTurn = session(id: "your-turn", status: .yourTurn, updatedAt: now)

        store.applyCollection(
            CollectionBatch(sessions: [allSet, onIt, yourTurn]),
            now: now
        )

        #expect(store.snapshot.sessions.map(\.id) == ["your-turn", "on-it", "all-set"])
        #expect(store.snapshot.selectedSessionID == "your-turn")
    }

    @Test func deduplicatesStandaloneCodexWhenT3HasRicherSession() {
        let store = makeStore()
        let now = Date()
        let workspace = "/tmp/shared-workspace"
        let t3 = session(
            id: "t3-session",
            agent: .codex,
            source: .t3Code,
            status: .onIt,
            updatedAt: now,
            workspacePath: workspace
        )
        let codex = session(
            id: "codex-session",
            agent: .codex,
            source: .codexLocal,
            status: .onIt,
            updatedAt: now,
            workspacePath: workspace + "/"
        )

        store.applyCollection(CollectionBatch(sessions: [codex, t3]), now: now)

        #expect(store.snapshot.sessions.count == 1)
        #expect(store.snapshot.sessions.first?.id == "t3-session")
    }

    @Test func promotesStaleOnItToStillThereAfterFiveMinutes() {
        let store = makeStore()
        let now = Date()
        let stale = session(
            id: "stale",
            status: .onIt,
            updatedAt: now.addingTimeInterval(-301)
        )
        let fresh = session(
            id: "fresh",
            status: .onIt,
            updatedAt: now.addingTimeInterval(-299)
        )

        var team = session(id: "team", source: .t3Code, status: .teamWork, updatedAt: stale.updatedAt)
        team.activeSubagentCount = 1
        var child = session(id: "child", source: .t3Code, status: .onIt, updatedAt: stale.updatedAt)
        child.isSubagent = true

        store.applyCollection(CollectionBatch(sessions: [stale, fresh, team, child]), now: now)

        let statuses = Dictionary(
            uniqueKeysWithValues: store.snapshot.sessions.map { ($0.id, $0.status) }
        )
        #expect(statuses["stale"] == .stillThere)
        #expect(statuses["fresh"] == .onIt)
        #expect(statuses["team"] == .teamWork)
        #expect(statuses["child"] == .onIt)
    }

    @Test func autoFocusesNewUrgentSessionUnlessManuallyPinned() {
        let store = makeStore()
        let now = Date()
        let working = session(
            id: "working",
            status: .onIt,
            updatedAt: now
        )
        store.applyCollection(CollectionBatch(sessions: [working]), now: now)
        #expect(store.snapshot.selectedSessionID == "working")

        let urgent = session(
            id: "urgent",
            status: .yourTurn,
            updatedAt: now
        )
        store.applyCollection(CollectionBatch(sessions: [working, urgent]), now: now)
        #expect(store.snapshot.selectedSessionID == "urgent")

        let lowerUrgent = session(
            id: "lower-urgent",
            status: .checkIn,
            updatedAt: now.addingTimeInterval(-1)
        )
        store.applyCollection(
            CollectionBatch(sessions: [working, urgent, lowerUrgent]),
            now: now
        )
        store.selectSession(id: "lower-urgent")
        store.applyCollection(
            CollectionBatch(sessions: [working, urgent, lowerUrgent]),
            now: now
        )
        #expect(store.snapshot.selectedSessionID == "lower-urgent")
    }

    @Test func demoPresetsExposeExpectedStatuses() {
        let expected: [(DemoPreset, AgentStatus?)] = [
            (.onIt, .onIt),
            (.teamWork, .teamWork),
            (.yourTurn, .yourTurn),
            (.overToYou, .overToYou),
            (.allSet, .allSet),
            (.checkIn, .checkIn),
            (.stillThere, .stillThere),
            (.idle, nil)
        ]
        for (preset, status) in expected {
            let snapshot = FizzBoxStore.makeDemoSnapshot(preset: preset)
            #expect(snapshot.sessions.first?.status == status)
        }

        let store = FizzBoxStore.demoStore()
        #expect(store.snapshot.sessions.count == 4)
        #expect(store.preferences.demoMode)
        store.setDemoPreset(.idle)
        #expect(store.snapshot.isIdle)
        #expect(store.preferences.demoMode)
    }

    @Test func coldLaunchResetsPersistedDemoModeToLiveMonitoring() throws {
        let directory = try TempDirectory()
        let base = directory.url.path
        let suiteName = "fizzbox.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var saved = FizzBoxPreferences()
        saved.workTheme = .fireflies
        saved.demoMode = true
        defaults.set(try JSONEncoder().encode(saved), forKey: "com.fizzbox.preferences.v1")

        let installer = HookInstaller(
            claudeSettingsPath: "\(base)/claude.json",
            cursorHooksPath: "\(base)/cursor.json",
            hookScriptPath: "\(base)/hook.sh",
            t3DBPath: "\(base)/t3.sqlite",
            codexDBPath: "\(base)/codex.sqlite",
            antigravityDBPath: "\(base)/antigravity.sqlite"
        )
        let store = FizzBoxStore(
            hookInstaller: installer,
            defaults: defaults,
            loadPersistedState: true,
            preferredPort: 0
        )

        #expect(store.preferences.workTheme == .fireflies)
        #expect(store.preferences.demoMode == false)
    }

    @Test func legacyPreferencesJSONDecodesWithDefaultIndicatorAndOctopusPalette() throws {
        let legacyJSON = #"""
        {
          "workTheme": "agentWeather",
          "idleTheme": "garden",
          "bezelStyle": "ceramicWhite",
          "sizePreset": "large",
          "windowLevel": "desktop",
          "alertCardStyle": "fullOrange",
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
        #expect(decoded.workTheme == .agentWeather)
        #expect(decoded.bezelStyle == .ceramicWhite)
        #expect(decoded.heroIndicatorStyle == .asterisk)
        #expect(decoded.octopusPalette == .cream)
        #expect(decoded.cloudPalette == .statusSync)
        #expect(decoded.pinnedIdleTheme == nil)
    }

    @Test func cycleDisplayScreenVisitsAllTenScreensAndWraps() {
        let store = makeStore()
        store.applyCollection(
            CollectionBatch(sessions: [session(id: "s1", status: .onIt, updatedAt: Date())])
        )
        #expect(store.preferences.workTheme == .glanceCard)
        #expect(store.preferences.pinnedIdleTheme == nil)

        var visited: [String] = ["work:\(store.preferences.workTheme.rawValue)"]
        for _ in 0..<10 {
            store.cycleDisplayScreen()
            if let idle = store.preferences.pinnedIdleTheme {
                visited.append("idle:\(idle.rawValue)")
            } else {
                visited.append("work:\(store.preferences.workTheme.rawValue)")
            }
        }

        let expected = [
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
        ]
        #expect(visited == expected)
    }

    @Test func legacySunIndicatorDecodesAsCloud() throws {
        let decoded = try JSONDecoder().decode(
            FizzBoxPreferences.self,
            from: Data(#"{"heroIndicatorStyle":"sun"}"#.utf8)
        )
        #expect(decoded.heroIndicatorStyle == .cloud)
    }

    @Test func triggerOctopusActionAndToggleIndicatorStyle() {
        let store = makeStore()
        #expect(store.preferences.heroIndicatorStyle == .asterisk)
        store.toggleHeroIndicatorStyle()
        #expect(store.preferences.heroIndicatorStyle == .octopus)
        store.toggleHeroIndicatorStyle()
        #expect(store.preferences.heroIndicatorStyle == .cloud)
        store.toggleHeroIndicatorStyle()
        #expect(store.preferences.heroIndicatorStyle == .asterisk)

        store.triggerOctopusAction(.easterEgg)
        let first = store.octopusActionTrigger
        #expect(first?.action == .easterEgg)

        store.triggerOctopusAction(.easterEgg)
        let second = store.octopusActionTrigger
        #expect(second?.action == .easterEgg)
        #expect(first?.id != second?.id)
    }

    @Test func mirrorPublishesDisplayPreferencesOnConnectAndChange() async throws {
        let store = makeStore()
        store.setDemoPreset(.teamWork)
        store.preferences.heroIndicatorStyle = .octopus
        store.start()
        defer { store.stop() }

        let port = store.snapshot.serverPort
        let url = try #require(URL(string: "http://127.0.0.1:\(port)/api/state"))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let (data, _) = try await URLSession.shared.data(from: url)
        let initial = try decoder.decode(FizzBoxSnapshot.self, from: data)
        #expect(initial.preferences?.heroIndicatorStyle == .octopus)
        #expect(initial.activeSession?.activeSubagentCount == 2)

        let socketURL = try #require(URL(string: "ws://127.0.0.1:\(port)/ws"))
        let socket = URLSession.shared.webSocketTask(with: URLRequest(url: socketURL, timeoutInterval: 5))
        socket.resume()
        defer { socket.cancel(with: .goingAway, reason: nil) }
        _ = try await socket.receive()

        store.preferences.bezelStyle = .ceramicWhite
        let message = try await socket.receive()
        guard case .string(let text) = message else {
            Issue.record("Missing WebSocket preference update")
            return
        }
        let updated = try decoder.decode(FizzBoxSnapshot.self, from: Data(text.utf8))
        #expect(updated.preferences?.bezelStyle == .ceramicWhite)
        #expect(updated.selectedSessionID == initial.selectedSessionID)
    }

    private func makeStore() -> FizzBoxStore {
        let directory = try? TempDirectory()
        let base = directory?.url.path ?? "/tmp/fizzbox-store-test-\(UUID().uuidString)"
        let installer = HookInstaller(
            claudeSettingsPath: "\(base)/claude.json",
            cursorHooksPath: "\(base)/cursor.json",
            hookScriptPath: "\(base)/hook.sh",
            t3DBPath: "\(base)/t3.sqlite",
            codexDBPath: "\(base)/codex.sqlite",
            antigravityDBPath: "\(base)/antigravity.sqlite"
        )
        let defaults = UserDefaults(suiteName: "fizzbox.tests.\(UUID().uuidString)") ?? .standard
        return FizzBoxStore(
            snapshot: FizzBoxSnapshot(pairingCode: "123456"),
            preferences: FizzBoxPreferences(),
            hookStatus: HookStatus(lastMessage: "unit-test"),
            t3Collector: T3CodeCollector(dbPath: "\(base)/missing-t3.sqlite"),
            codexCollector: CodexCollector(dbPath: "\(base)/missing-codex.sqlite"),
            antigravityCollector: AntigravityCollector(dbPath: "\(base)/missing-antigravity.sqlite"),
            hookInstaller: installer,
            systemMetrics: SystemMetrics(),
            defaults: defaults,
            loadPersistedState: false,
            preferredPort: 0,
            pollInterval: 10
        )
    }

    private func session(
        id: String,
        agent: AgentKind = .claude,
        source: SessionSource = .t3Code,
        status: AgentStatus,
        updatedAt: Date,
        workspacePath: String? = nil
    ) -> AgentSession {
        AgentSession(
            id: id,
            agent: agent,
            source: source,
            status: status,
            title: id,
            startedAt: updatedAt.addingTimeInterval(-60),
            updatedAt: updatedAt,
            orchestratedByT3: source == .t3Code,
            workspacePath: workspacePath
        )
    }
}
