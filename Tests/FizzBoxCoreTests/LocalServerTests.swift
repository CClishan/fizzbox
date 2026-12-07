import Foundation
import Testing
@testable import FizzBoxCore

@Suite("LocalServerTests")
struct LocalServerTests {
    @Test func acceptsRawHookJSONAndServesUpdatedState() async throws {
        let initial = FizzBoxSnapshot(
            sessions: [],
            stats: DailyStats(completedCount: 1),
            serverPort: 0,
            pairingCode: "654321"
        )
        let snapshotBox = LockedBox(initial)
        let eventBox = LockedBox<[IngestEvent]>([])

        let server = LocalServer(
            preferredPort: 0,
            snapshotProvider: { snapshotBox.value },
            htmlProvider: { "<html><body>fizzbox-test</body></html>" },
            pairingCodeProvider: { snapshotBox.value.pairingCode },
            onEvent: { event in
                eventBox.withValue { $0.append(event) }
                snapshotBox.withValue { snapshot in
                    let id = event.sessionId ?? "hook-session"
                    if !snapshot.sessions.contains(where: { $0.id == id }) {
                        snapshot.sessions.append(
                            AgentSession(
                                id: id,
                                agent: .claude,
                                source: .claudeHook,
                                status: .yourTurn,
                                title: event.title ?? "Permission requested",
                                promptSummary: event.promptSummary,
                                targetBundleID: AgentKind.claude.defaultBundleID
                            )
                        )
                    }
                }
            }
        )

        let port = try server.start()
        defer { server.stop() }
        #expect(port > 0)

        let baseURL = try #require(URL(string: "http://127.0.0.1:\(port)"))
        let (homeData, homeResponse) = try await URLSession.shared.data(from: baseURL)
        #expect((homeResponse as? HTTPURLResponse)?.statusCode == 200)
        #expect(String(decoding: homeData, as: UTF8.self).contains("fizzbox-test"))

        let rawHook: [String: Any] = [
            "session_id": "claude-session-1",
            "hook_event_name": "PermissionRequest",
            "tool_name": "Bash",
            "cwd": "/tmp/fizzbox-project",
            "prompt": "Allow the command?",
            "message": "Claude needs permission"
        ]
        let rawBody = try JSONSerialization.data(withJSONObject: rawHook, options: [.sortedKeys])
        var rawRequest = URLRequest(
            url: try #require(URL(string: "http://127.0.0.1:\(port)/api/event?agent=claude&event=PermissionRequest"))
        )
        rawRequest.httpMethod = "POST"
        rawRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rawRequest.httpBody = rawBody
        let (_, rawResponse) = try await URLSession.shared.data(for: rawRequest)
        #expect((rawResponse as? HTTPURLResponse)?.statusCode == 200)

        let firstEvent = try #require(eventBox.value.first)
        #expect(firstEvent.sessionId == "claude-session-1")
        #expect(firstEvent.event == "PermissionRequest")
        #expect(firstEvent.agent == "claude")
        #expect(firstEvent.toolName == "Bash")
        #expect(firstEvent.cwd == "/tmp/fizzbox-project")
        #expect(firstEvent.promptSummary == "Allow the command?")

        let cleanEvent = IngestEvent(
            sessionId: "cursor-session-1",
            agent: "cursor",
            event: "stop",
            title: "Finished task",
            projectName: "fizzbox",
            promptSummary: "All checks passed",
            cwd: "/tmp/fizzbox-project"
        )
        var cleanRequest = URLRequest(
            url: try #require(URL(string: "http://127.0.0.1:\(port)/api/event"))
        )
        cleanRequest.httpMethod = "POST"
        cleanRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        cleanRequest.httpBody = try JSONEncoder().encode(cleanEvent)
        let (_, cleanResponse) = try await URLSession.shared.data(for: cleanRequest)
        #expect((cleanResponse as? HTTPURLResponse)?.statusCode == 200)
        #expect(eventBox.value.count == 2)
        #expect(eventBox.value.last?.sessionId == "cursor-session-1")

        let (stateData, stateResponse) = try await URLSession.shared.data(
            from: try #require(URL(string: "http://127.0.0.1:\(port)/api/state"))
        )
        #expect((stateResponse as? HTTPURLResponse)?.statusCode == 200)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let snapshot = try decoder.decode(FizzBoxSnapshot.self, from: stateData)
        #expect(snapshot.pairingCode == "654321")
        #expect(snapshot.sessions.contains { $0.id == "claude-session-1" })
    }

    @Test func webSocketSendsImmediateSnapshot() async throws {
        let session = AgentSession(
            id: "ws-session",
            agent: .codex,
            source: .t3Code,
            status: .onIt,
            title: "WebSocket task",
            targetBundleID: AgentKind.codex.defaultBundleID
        )
        let snapshot = FizzBoxSnapshot(
            sessions: [session],
            selectedSessionID: session.id,
            pairingCode: "112233"
        )
        let server = LocalServer(
            preferredPort: 0,
            snapshotProvider: { snapshot },
            pairingCodeProvider: { snapshot.pairingCode }
        )
        let port = try server.start()
        defer { server.stop() }

        let url = try #require(URL(string: "ws://127.0.0.1:\(port)/ws?code=112233"))
        let task = URLSession.shared.webSocketTask(with: url)
        task.resume()
        defer { task.cancel(with: .goingAway, reason: nil) }

        let message = try await task.receive()
        guard case .string(let text) = message else {
            Issue.record("Expected a text WebSocket frame.")
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(FizzBoxSnapshot.self, from: Data(text.utf8))
        #expect(decoded.sessions.first?.id == "ws-session")
        #expect(decoded.pairingCode == "112233")
    }

    @Test func servesSelectedCardAsPlainTextForShortcuts() async throws {
        let team = AgentSession(id: "team", agent: .codex, source: .t3Code, status: .teamWork,
                                title: "发布检查", activeSubagentCount: 2)
        let other = AgentSession(id: "other", agent: .claude, source: .claudeHook, status: .onIt, title: "Other task")
        let snapshot = LockedBox(FizzBoxSnapshot(sessions: [other, team], selectedSessionID: team.id))
        let server = LocalServer(preferredPort: 0, snapshotProvider: { snapshot.value })
        let port = try server.start()
        defer { server.stop() }
        let url = try #require(URL(string: "http://127.0.0.1:\(port)/api/glance"))

        let (data, response) = try await URLSession.shared.data(from: url)
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        #expect(response.mimeType == "text/plain")
        #expect(String(decoding: data, as: UTF8.self) == "team work.\n2 subagents\n发布检查")

        snapshot.withValue { $0.sessions = [] }
        let (idleData, _) = try await URLSession.shared.data(from: url)
        #expect(String(decoding: idleData, as: UTF8.self) == "all quiet.")
    }

    @Test func fallsBackWhenPreferredPortIsOccupied() throws {
        let first = LocalServer(preferredPort: 0)
        let firstPort = try first.start()
        defer { first.stop() }

        let second = LocalServer(preferredPort: firstPort)
        let secondPort = try second.start()
        defer { second.stop() }

        #expect(secondPort != firstPort)
        #expect(secondPort >= firstPort)
        #expect(secondPort <= firstPort + 10)
    }
}

private final class LockedBox<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: Value

    init(_ value: Value) {
        storage = value
    }

    var value: Value {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func withValue(_ body: (inout Value) -> Void) {
        lock.lock()
        body(&storage)
        lock.unlock()
    }
}
