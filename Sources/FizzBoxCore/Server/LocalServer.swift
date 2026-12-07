import CryptoKit
import Darwin
import Foundation
import Network

public enum LocalServerError: Error, LocalizedError, Sendable {
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .failed(let message):
            return message
        }
    }
}

public final class LocalServer: @unchecked Sendable {
    public typealias SnapshotProvider = @Sendable () -> FizzBoxSnapshot
    public typealias HTMLProvider = @Sendable () -> String
    public typealias PairingCodeProvider = @Sendable () -> String
    public typealias EventHandler = @Sendable (IngestEvent) -> Void

    public static var defaultHTML: String {
        """
        <!doctype html>
        <html lang="en">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <title>FizzBox</title>
        </head>
        <body style="font-family:-apple-system,BlinkMacSystemFont,sans-serif;padding:32px">
          <h1>FizzBox</h1>
          <p>Local mirror server is running.</p>
        </body>
        </html>
        """
    }

    private let preferredPort: Int
    private let queue = DispatchQueue(label: "com.fizzbox.local-server", qos: .userInitiated)
    private let stateLock = NSLock()
    private let configuration: ServerConfiguration
    private let onEvent: EventHandler

    private var _port: Int
    private var _isRunning = false
    private var listener: NWListener?
    private var connections: [UUID: ConnectionContext] = [:]
    private var webSocketClients: Set<UUID> = []

    public var port: Int {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _port
    }

    public var isRunning: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _isRunning
    }

    public var endpoint: URL? {
        URL(string: "http://127.0.0.1:\(port)")
    }

    public init(
        preferredPort: Int = 41731,
        snapshotProvider: @escaping SnapshotProvider = { FizzBoxSnapshot() },
        htmlProvider: @escaping HTMLProvider = { LocalServer.defaultHTML },
        pairingCodeProvider: @escaping PairingCodeProvider = { "000000" },
        onEvent: @escaping EventHandler = { _ in }
    ) {
        self.preferredPort = preferredPort
        self._port = preferredPort
        self.configuration = ServerConfiguration(
            snapshotProvider: snapshotProvider,
            htmlProvider: htmlProvider,
            pairingCodeProvider: pairingCodeProvider
        )
        self.onEvent = onEvent
    }

    @discardableResult
    public func start() throws -> Int {
        stateLock.lock()
        if _isRunning {
            let runningPort = _port
            stateLock.unlock()
            return runningPort
        }
        stateLock.unlock()

        let candidates: [Int]
        if preferredPort == 0 {
            candidates = [0]
        } else {
            candidates = (0...10).map { preferredPort + $0 }
        }

        var lastError: Error?
        for candidate in candidates {
            do {
                let listener = try makeListener(port: candidate)
                let probe = StartProbe()
                let semaphore = DispatchSemaphore(value: 0)

                listener.stateUpdateHandler = { [weak self, weak listener] state in
                    switch state {
                    case .ready:
                        if probe.settle(.success(())) {
                            semaphore.signal()
                        }
                    case .failed(let error):
                        if probe.settle(.failure(error)) {
                            semaphore.signal()
                        } else if let self, let listener {
                            self.listenerFailed(listener, error: error)
                        }
                    default:
                        break
                    }
                }
                listener.start(queue: queue)

                let waitResult = semaphore.wait(timeout: .now() + 3)
                if waitResult == .success, probe.succeeded {
                    let actualPort = Int(listener.port?.rawValue ?? UInt16(candidate))
                    stateLock.lock()
                    self.listener = listener
                    _port = actualPort
                    _isRunning = true
                    stateLock.unlock()
                    return actualPort
                }

                if let error = probe.error {
                    lastError = error
                } else if waitResult == .timedOut {
                    lastError = LocalServerError.failed("Listener start timed out on port \(candidate).")
                }
                listener.cancel()
            } catch {
                lastError = error
            }
        }

        throw LocalServerError.failed(
            lastError?.localizedDescription ?? "No free port available."
        )
    }

    public func stop() {
        stateLock.lock()
        let listener = self.listener
        self.listener = nil
        _isRunning = false
        stateLock.unlock()

        listener?.cancel()
        queue.async { [weak self] in
            guard let self else { return }
            for context in self.connections.values {
                context.connection.cancel()
            }
            self.connections.removeAll()
            self.webSocketClients.removeAll()
        }
    }

    public func setHTMLProvider(_ provider: @escaping HTMLProvider) {
        configuration.setHTMLProvider(provider)
    }

    public func broadcast(snapshot: FizzBoxSnapshot) {
        guard let data = encode(snapshot) else { return }
        queue.async { [weak self] in
            guard let self else { return }
            for id in self.webSocketClients {
                guard let context = self.connections[id], !context.isClosed else { continue }
                self.sendFrame(context: context, opcode: 0x1, payload: data)
            }
        }
    }

    public func computeLANURL(port: Int) -> String? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return nil }
        defer { freeifaddrs(head) }

        var candidates: [(name: String, address: String)] = []
        var pointer: UnsafeMutablePointer<ifaddrs>? = first
        while let current = pointer {
            defer { pointer = current.pointee.ifa_next }
            guard let address = current.pointee.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET) else { continue }
            let flags = Int32(bitPattern: current.pointee.ifa_flags)
            guard (flags & IFF_UP) != 0, (flags & IFF_LOOPBACK) == 0 else { continue }

            let name = String(cString: current.pointee.ifa_name)
            var host = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            let converted = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { socket in
                var ipv4 = socket.pointee.sin_addr
                return inet_ntop(AF_INET, &ipv4, &host, socklen_t(INET_ADDRSTRLEN))
            }
            guard converted != nil else { continue }
            let bytes = host.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
            candidates.append((name, String(decoding: bytes, as: UTF8.self)))
        }

        let preferred = candidates.first { $0.name == "en0" }
            ?? candidates.first { $0.name == "en1" }
            ?? candidates.first
        guard let preferred, !preferred.address.isEmpty, preferred.address != "0.0.0.0" else {
            return nil
        }
        return "http://\(preferred.address):\(port)"
    }

    private func makeListener(port: Int) throws -> NWListener {
        guard let endpointPort = NWEndpoint.Port(rawValue: UInt16(port)) else {
            throw LocalServerError.failed("Invalid port \(port).")
        }
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        let listener = try NWListener(using: parameters, on: endpointPort)
        listener.service = NWListener.Service(name: "FizzBox", type: "_fizzbox._tcp")
        listener.newConnectionHandler = { [weak self] connection in
            self?.accept(connection)
        }
        return listener
    }

    private func listenerFailed(_ listener: NWListener, error: NWError) {
        stateLock.lock()
        let isCurrent = self.listener === listener
        if isCurrent {
            self.listener = nil
            _isRunning = false
        }
        stateLock.unlock()
    }

    private func accept(_ connection: NWConnection) {
        let context = ConnectionContext(connection: connection)
        connections[context.id] = context

        connection.stateUpdateHandler = { [weak self, weak context] state in
            guard let self, let context else { return }
            switch state {
            case .ready:
                self.receiveHTTP(context)
            case .failed, .cancelled:
                self.close(context)
            default:
                break
            }
        }
        connection.start(queue: queue)
    }

    private func receiveHTTP(_ context: ConnectionContext) {
        context.connection.receive(
            minimumIncompleteLength: 1,
            maximumLength: 64 * 1_024
        ) { [weak self, weak context] data, _, isComplete, error in
            guard let self, let context, !context.isClosed else { return }
            if let error {
                _ = error
                self.close(context)
                return
            }
            if let data {
                context.buffer.append(data)
            }
            if context.buffer.count > 1_024 * 1_024 {
                self.sendHTTP(
                    context: context,
                    status: 413,
                    contentType: "application/json; charset=utf-8",
                    body: Data(#"{"error":"payload_too_large"}"#.utf8)
                )
                return
            }

            switch self.parseHTTP(context.buffer) {
            case .complete(let request):
                context.buffer.removeAll(keepingCapacity: true)
                self.handle(request, context: context)
            case .invalid:
                self.sendHTTP(
                    context: context,
                    status: 400,
                    contentType: "application/json; charset=utf-8",
                    body: Data(#"{"error":"bad_request"}"#.utf8)
                )
            case .incomplete:
                if isComplete {
                    self.close(context)
                } else {
                    self.receiveHTTP(context)
                }
            }
        }
    }

    private func handle(_ request: HTTPRequest, context: ConnectionContext) {
        let path = request.pathOnly
        let query = request.query

        switch (request.method, path) {
        case ("GET", "/"):
            let html = configuration.html()
            sendHTTP(
                context: context,
                status: 200,
                contentType: "text/html; charset=utf-8",
                body: Data(html.utf8)
            )

        case ("GET", "/api/state"):
            guard isAuthorized(context: context, queryCode: query["code"], headers: request.headers) else {
                sendUnauthorized(context)
                return
            }
            sendSnapshot(context: context, snapshot: configuration.snapshot())

        case ("GET", "/api/glance"):
            guard isAuthorized(context: context, queryCode: query["code"], headers: request.headers) else {
                sendUnauthorized(context)
                return
            }
            let session = configuration.snapshot().activeSession
            let status = session?.status ?? .idle
            let headline = "\(status.headlineTop) \(status.headlineBottom)"
            let text = [headline, session?.activeSubagentSummary, session?.title]
                .compactMap { $0 }.joined(separator: "\n")
            sendHTTP(context: context, status: 200, contentType: "text/plain; charset=utf-8", body: Data(text.utf8))

        case ("POST", "/api/event"):
            guard isLoopback(context.connection) else {
                sendHTTP(
                    context: context,
                    status: 403,
                    contentType: "application/json; charset=utf-8",
                    body: Data(#"{"error":"loopback_only"}"#.utf8)
                )
                return
            }
            let event = HookEventDecoder.decode(
                data: request.body,
                queryAgent: query["agent"],
                queryEvent: query["event"]
            )
            onEvent(event)
            sendHTTP(
                context: context,
                status: 200,
                contentType: "application/json; charset=utf-8",
                body: Data(#"{"ok":true}"#.utf8)
            )

        case ("GET", "/ws"):
            handleWebSocket(request, context: context)

        default:
            sendHTTP(
                context: context,
                status: 404,
                contentType: "application/json; charset=utf-8",
                body: Data(#"{"error":"not_found"}"#.utf8)
            )
        }
    }

    private func handleWebSocket(_ request: HTTPRequest, context: ConnectionContext) {
        guard isAuthorized(
            context: context,
            queryCode: request.query["code"],
            headers: request.headers
        ) else {
            sendUnauthorized(context)
            return
        }
        guard request.headers["upgrade"]?.lowercased() == "websocket",
              let key = request.headers["sec-websocket-key"] else {
            sendHTTP(
                context: context,
                status: 400,
                contentType: "text/plain; charset=utf-8",
                body: Data("WebSocket upgrade required".utf8)
            )
            return
        }

        let magic = key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
        let digest = Insecure.SHA1.hash(data: Data(magic.utf8))
        let accept = Data(digest).base64EncodedString()
        let response = """
        HTTP/1.1 101 Switching Protocols\r
        Upgrade: websocket\r
        Connection: Upgrade\r
        Sec-WebSocket-Accept: \(accept)\r
        \r

        """
        guard let responseData = response.data(using: .utf8) else {
            close(context)
            return
        }

        context.isWebSocket = true
        webSocketClients.insert(context.id)
        context.connection.send(content: responseData, completion: .contentProcessed { _ in })
        if let latest = encode(configuration.snapshot()) {
            sendFrame(context: context, opcode: 0x1, payload: latest)
        }
        receiveWebSocket(context)
    }

    private func receiveWebSocket(_ context: ConnectionContext) {
        context.connection.receive(
            minimumIncompleteLength: 1,
            maximumLength: 64 * 1_024
        ) { [weak self, weak context] data, _, isComplete, error in
            guard let self, let context, !context.isClosed else { return }
            if let data {
                context.buffer.append(data)
            }
            self.processWebSocketFrames(context)
            if error != nil || isComplete {
                self.close(context)
            } else if !context.isClosed {
                self.receiveWebSocket(context)
            }
        }
    }

    private func processWebSocketFrames(_ context: ConnectionContext) {
        while context.buffer.count >= 2 {
            let first = context.buffer[0]
            let second = context.buffer[1]
            let opcode = first & 0x0F
            let masked = (second & 0x80) != 0
            var length = Int(second & 0x7F)
            var offset = 2

            if length == 126 {
                guard context.buffer.count >= 4 else { return }
                length = (Int(context.buffer[2]) << 8) | Int(context.buffer[3])
                offset = 4
            } else if length == 127 {
                guard context.buffer.count >= 10 else { return }
                var largeLength: UInt64 = 0
                for index in 2..<10 {
                    largeLength = (largeLength << 8) | UInt64(context.buffer[index])
                }
                guard largeLength <= 1_024 * 1_024 else {
                    close(context)
                    return
                }
                length = Int(largeLength)
                offset = 10
            }

            guard masked, context.buffer.count >= offset + 4 + length else {
                if !masked {
                    close(context)
                }
                return
            }

            var mask: [UInt8] = []
            mask.reserveCapacity(4)
            for index in offset..<(offset + 4) {
                mask.append(context.buffer[index])
            }
            offset += 4

            var payload = Data()
            payload.reserveCapacity(length)
            for index in 0..<length {
                payload.append(context.buffer[offset + index] ^ mask[index % 4])
            }
            context.buffer.removeFirst(offset + length)

            switch opcode {
            case 0x8:
                sendClose(context: context, payload: payload)
                return
            case 0x9:
                sendFrame(context: context, opcode: 0xA, payload: payload)
            case 0xA, 0x1, 0x2, 0x0:
                break
            default:
                close(context)
                return
            }
        }
    }

    private func sendFrame(context: ConnectionContext, opcode: UInt8, payload: Data) {
        guard !context.isClosed else { return }
        var frame = Data([0x80 | opcode])
        let count = payload.count
        if count < 126 {
            frame.append(UInt8(count))
        } else if count <= 65_535 {
            frame.append(126)
            frame.append(UInt8((count >> 8) & 0xFF))
            frame.append(UInt8(count & 0xFF))
        } else {
            frame.append(127)
            let value = UInt64(count)
            for shift in stride(from: 56, through: 0, by: -8) {
                frame.append(UInt8((value >> UInt64(shift)) & 0xFF))
            }
        }
        frame.append(payload)
        context.connection.send(content: frame, completion: .contentProcessed { [weak self, weak context] error in
            if error != nil, let self, let context {
                self.close(context)
            }
        })
    }

    private func sendClose(context: ConnectionContext, payload: Data) {
        guard !context.isClosed else { return }
        var frame = Data([0x88])
        if payload.count < 126 {
            frame.append(UInt8(payload.count))
        } else {
            frame.append(126)
            frame.append(UInt8((payload.count >> 8) & 0xFF))
            frame.append(UInt8(payload.count & 0xFF))
        }
        frame.append(payload)
        context.connection.send(content: frame, completion: .contentProcessed { [weak self, weak context] _ in
            if let self, let context {
                self.close(context)
            }
        })
    }

    private func close(_ context: ConnectionContext) {
        guard !context.isClosed else { return }
        context.isClosed = true
        webSocketClients.remove(context.id)
        connections.removeValue(forKey: context.id)
        context.connection.cancel()
    }

    private func sendUnauthorized(_ context: ConnectionContext) {
        sendHTTP(
            context: context,
            status: 401,
            contentType: "application/json; charset=utf-8",
            body: Data(#"{"error":"pairing_required"}"#.utf8)
        )
    }

    private func sendSnapshot(context: ConnectionContext, snapshot: FizzBoxSnapshot) {
        guard let data = encode(snapshot) else {
            sendHTTP(
                context: context,
                status: 500,
                contentType: "application/json; charset=utf-8",
                body: Data(#"{"error":"encoding_failed"}"#.utf8)
            )
            return
        }
        sendHTTP(
            context: context,
            status: 200,
            contentType: "application/json; charset=utf-8",
            body: data
        )
    }

    private func sendHTTP(
        context: ConnectionContext,
        status: Int,
        contentType: String,
        body: Data
    ) {
        guard !context.isClosed else { return }
        let reason: String
        switch status {
        case 200: reason = "OK"
        case 400: reason = "Bad Request"
        case 401: reason = "Unauthorized"
        case 403: reason = "Forbidden"
        case 404: reason = "Not Found"
        case 413: reason = "Payload Too Large"
        case 500: reason = "Internal Server Error"
        default: reason = "Error"
        }
        let header = """
        HTTP/1.1 \(status) \(reason)\r
        Content-Type: \(contentType)\r
        Content-Length: \(body.count)\r
        Cache-Control: no-store\r
        Connection: close\r
        \r

        """
        var response = Data(header.utf8)
        response.append(body)
        context.connection.send(content: response, completion: .contentProcessed { [weak self, weak context] _ in
            if let self, let context {
                self.close(context)
            }
        })
    }

    private func isAuthorized(
        context: ConnectionContext,
        queryCode: String?,
        headers: [String: String]
    ) -> Bool {
        if isLoopback(context.connection) {
            return true
        }
        let supplied = queryCode ?? headers["x-fizzbox-code"]
        return supplied == configuration.pairingCode()
    }

    private func isLoopback(_ connection: NWConnection) -> Bool {
        switch connection.endpoint {
        case .hostPort(let host, _):
            switch host {
            case .ipv4(let address):
                return address.rawValue == Data([127, 0, 0, 1])
            case .ipv6(let address):
                return address.rawValue == Data([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1])
            case .name(let name, _):
                return name.lowercased() == "localhost"
            @unknown default:
                return false
            }
        default:
            return false
        }
    }

    private func encode(_ snapshot: FizzBoxSnapshot) -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(snapshot)
    }

    private func parseHTTP(_ data: Data) -> HTTPParseOutcome {
        let headerDelimiter = Data("\r\n\r\n".utf8)
        let alternateDelimiter = Data("\n\n".utf8)
        let headerRange: Range<Data.Index>
        if let range = data.range(of: headerDelimiter) {
            headerRange = range
        } else if let range = data.range(of: alternateDelimiter) {
            headerRange = range
        } else {
            return data.count > 64 * 1_024 ? .invalid : .incomplete
        }

        guard let headerText = String(data: data[..<headerRange.lowerBound], encoding: .utf8) else {
            return .invalid
        }
        var lines = headerText.components(separatedBy: "\r\n")
        if lines.count == 1 {
            lines = headerText.components(separatedBy: "\n")
        }
        guard let requestLine = lines.first else { return .invalid }
        let parts = requestLine.split(separator: " ", maxSplits: 2).map(String.init)
        guard parts.count >= 2 else { return .invalid }

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = String(line[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()
            let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            headers[key] = value
        }

        let contentLength: Int
        if let rawLength = headers["content-length"] {
            guard let parsed = Int(rawLength), parsed >= 0 else { return .invalid }
            contentLength = parsed
        } else {
            contentLength = 0
        }
        let bodyStart = headerRange.upperBound
        guard data.count >= bodyStart + contentLength else { return .incomplete }
        let body = data.subdata(in: bodyStart..<(bodyStart + contentLength))
        return .complete(
            HTTPRequest(
                method: parts[0].uppercased(),
                path: parts[1],
                headers: headers,
                body: body
            )
        )
    }
}

private final class ServerConfiguration: @unchecked Sendable {
    private let lock = NSLock()
    private var snapshotProvider: LocalServer.SnapshotProvider
    private var htmlProvider: LocalServer.HTMLProvider
    private var pairingCodeProvider: LocalServer.PairingCodeProvider

    init(
        snapshotProvider: @escaping LocalServer.SnapshotProvider,
        htmlProvider: @escaping LocalServer.HTMLProvider,
        pairingCodeProvider: @escaping LocalServer.PairingCodeProvider
    ) {
        self.snapshotProvider = snapshotProvider
        self.htmlProvider = htmlProvider
        self.pairingCodeProvider = pairingCodeProvider
    }

    func snapshot() -> FizzBoxSnapshot {
        lock.lock()
        let provider = snapshotProvider
        lock.unlock()
        return provider()
    }

    func html() -> String {
        lock.lock()
        let provider = htmlProvider
        lock.unlock()
        return provider()
    }

    func pairingCode() -> String {
        lock.lock()
        let provider = pairingCodeProvider
        lock.unlock()
        return provider()
    }

    func setHTMLProvider(_ provider: @escaping LocalServer.HTMLProvider) {
        lock.lock()
        htmlProvider = provider
        lock.unlock()
    }
}

private final class StartProbe: @unchecked Sendable {
    private let lock = NSLock()
    private var result: Result<Void, Error>?

    func settle(_ result: Result<Void, Error>) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard self.result == nil else { return false }
        self.result = result
        return true
    }

    var succeeded: Bool {
        lock.lock()
        defer { lock.unlock() }
        if case .success = result { return true }
        return false
    }

    var error: Error? {
        lock.lock()
        defer { lock.unlock() }
        if case .failure(let error) = result { return error }
        return nil
    }
}

private final class ConnectionContext: @unchecked Sendable {
    let id = UUID()
    let connection: NWConnection
    var buffer = Data()
    var isWebSocket = false
    var isClosed = false

    init(connection: NWConnection) {
        self.connection = connection
    }
}

private struct HTTPRequest {
    var method: String
    var path: String
    var headers: [String: String]
    var body: Data

    var pathOnly: String {
        URLComponents(string: path)?.path ?? path.split(separator: "?").first.map(String.init) ?? path
    }

    var query: [String: String] {
        guard let items = URLComponents(string: path)?.queryItems else { return [:] }
        var values: [String: String] = [:]
        for item in items {
            values[item.name] = item.value ?? ""
        }
        return values
    }
}

private enum HTTPParseOutcome {
    case incomplete
    case invalid
    case complete(HTTPRequest)
}

enum HookEventDecoder {
    static func decode(data: Data, queryAgent: String?, queryEvent: String?) -> IngestEvent {
        let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let object = root ?? [:]

        let sessionID = string(in: object, keys: ["sessionId", "session_id", "conversation_id", "thread_id"])
        let agent = string(in: object, keys: ["agent", "provider", "model_provider"]) ?? queryAgent
        let event = string(
            in: object,
            keys: ["event", "event_name", "hook_event_name", "type"]
        ) ?? queryEvent
        let status = string(in: object, keys: ["status", "state"])
        let title = string(in: object, keys: ["title", "session_title"])
        let projectName = string(in: object, keys: ["projectName", "project_name"])
        let prompt = string(
            in: object,
            keys: ["promptSummary", "prompt_summary", "prompt", "message"]
        )
        let cwd = string(in: object, keys: ["cwd", "workspace", "working_directory"])
        let toolName = string(in: object, keys: ["toolName", "tool_name"])
        let timestamp = CollectorParsing.date(from: value(in: object, keys: ["timestamp", "time", "created_at"]))

        return IngestEvent(
            sessionId: sessionID,
            agent: agent,
            event: event,
            status: status,
            title: title,
            projectName: projectName,
            promptSummary: prompt,
            cwd: cwd,
            toolName: toolName,
            timestamp: timestamp
        )
    }

    private static func string(in object: [String: Any], keys: [String]) -> String? {
        for key in keys {
            for (candidate, value) in object where candidate.lowercased() == key.lowercased() {
                if let string = value as? String {
                    let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        return trimmed
                    }
                }
            }
        }
        return nil
    }

    private static func value(in object: [String: Any], keys: [String]) -> Any? {
        for key in keys {
            for (candidate, value) in object where candidate.lowercased() == key.lowercased() {
                return value
            }
        }
        return nil
    }
}
