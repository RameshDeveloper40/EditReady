import Foundation

nonisolated enum MCPHTTPRequestParser {
    static let maximumBodyBytes = 1_048_576

    enum ParseResult: Equatable {
        case needMoreData
        case complete(MCPHTTPRequest)
        case failure(String)
    }

    static func parse(_ data: Data) -> ParseResult {
        guard let headerRange = data.range(of: Data("\r\n\r\n".utf8)) else {
            return data.count > maximumBodyBytes + 65_536 ? .failure("Request headers too large.") : .needMoreData
        }
        guard let headerText = String(data: data[..<headerRange.lowerBound], encoding: .utf8) else {
            return .failure("Malformed request headers.")
        }
        var lines = headerText.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else {
            return .failure("Missing request line.")
        }
        let requestParts = requestLine.split(separator: " ")
        guard requestParts.count >= 2 else {
            return .failure("Malformed request line.")
        }
        lines.removeFirst()
        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[name] = value
        }
        let contentLength = Int(headers["content-length"] ?? "0") ?? 0
        guard contentLength >= 0, contentLength <= maximumBodyBytes else {
            return .failure("Request body too large.")
        }
        let bodyStart = headerRange.upperBound
        guard data.count - bodyStart >= contentLength else {
            return .needMoreData
        }
        let body = Data(data[bodyStart..<bodyStart + contentLength])
        return .complete(
            MCPHTTPRequest(
                method: String(requestParts[0]),
                path: String(requestParts[1]),
                headers: headers,
                body: body
            )
        )
    }
}

enum MCPHTTPServerError: LocalizedError, Equatable {
    case socketCreationFailed
    case bindFailed
    case listenFailed

    var errorDescription: String? {
        switch self {
        case .socketCreationFailed:
            return "Could not create the MCP server socket."
        case .bindFailed:
            return "Could not bind the MCP server to the requested port."
        case .listenFailed:
            return "Could not start listening for MCP clients."
        }
    }
}

@MainActor
final class MCPHTTPServer {
    typealias Handler = @MainActor @Sendable (MCPHTTPRequest) async -> MCPHTTPReply

    private var listeningSocket: Int32 = -1
    private(set) var port: UInt16 = 0

    var isRunning: Bool { listeningSocket >= 0 }

    @discardableResult
    func start(port requestedPort: UInt16, handler: @escaping Handler) throws -> UInt16 {
        stop()
        let socketFD = socket(AF_INET, SOCK_STREAM, 0)
        guard socketFD >= 0 else { throw MCPHTTPServerError.socketCreationFailed }
        var reuseAddress: Int32 = 1
        setsockopt(socketFD, SOL_SOCKET, SO_REUSEADDR, &reuseAddress, socklen_t(MemoryLayout<Int32>.size))

        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = requestedPort.bigEndian
        address.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        let bindResult = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { rawPointer in
                bind(socketFD, rawPointer, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0 else {
            close(socketFD)
            throw MCPHTTPServerError.bindFailed
        }
        guard listen(socketFD, 4) == 0 else {
            close(socketFD)
            throw MCPHTTPServerError.listenFailed
        }

        var boundAddress = sockaddr_in()
        var boundLength = socklen_t(MemoryLayout<sockaddr_in>.size)
        withUnsafeMutablePointer(to: &boundAddress) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { rawPointer in
                _ = getsockname(socketFD, rawPointer, &boundLength)
            }
        }
        port = UInt16(bigEndian: boundAddress.sin_port)
        listeningSocket = socketFD

        let thread = Thread {
            MCPConnectionLoop.run(listeningSocket: socketFD, handler: handler)
        }
        thread.name = "EditReady MCP server"
        thread.start()
        return port
    }

    func stop() {
        guard listeningSocket >= 0 else { return }
        shutdown(listeningSocket, SHUT_RDWR)
        close(listeningSocket)
        listeningSocket = -1
        port = 0
    }
}

nonisolated enum MCPConnectionLoop {
    static func run(listeningSocket: Int32, handler: @escaping MCPHTTPServer.Handler) {
        while true {
            var clientAddress = sockaddr()
            var clientLength = socklen_t(MemoryLayout<sockaddr>.size)
            let clientSocket = accept(listeningSocket, &clientAddress, &clientLength)
            guard clientSocket >= 0 else { return }
            serve(clientSocket: clientSocket, handler: handler)
            close(clientSocket)
        }
    }

    private static func serve(clientSocket: Int32, handler: @escaping MCPHTTPServer.Handler) {
        var noSignal: Int32 = 1
        setsockopt(clientSocket, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, socklen_t(MemoryLayout<Int32>.size))
        var timeout = timeval(tv_sec: 30, tv_usec: 0)
        setsockopt(clientSocket, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(clientSocket, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))

        var buffer = Data()
        while true {
            switch MCPHTTPRequestParser.parse(buffer) {
            case .complete(let request):
                let semaphore = DispatchSemaphore(value: 0)
                Task { @MainActor in
                    let reply = await handler(request)
                    write(reply, to: clientSocket)
                    semaphore.signal()
                }
                semaphore.wait()
                return
            case .failure(let message):
                write(
                    .plainText(message, status: 400, reason: "Bad Request"),
                    to: clientSocket
                )
                return
            case .needMoreData:
                var chunk = [UInt8](repeating: 0, count: 16_384)
                let received = read(clientSocket, &chunk, chunk.count)
                guard received > 0 else { return }
                buffer.append(contentsOf: chunk[0..<received])
            }
        }
    }

    static func write(_ reply: MCPHTTPReply, to socket: Int32) {
        var headers = reply.headers
        headers["Content-Length"] = String(reply.body.count)
        headers["Connection"] = "close"
        var head = "HTTP/1.1 \(reply.status) \(reply.reason)\r\n"
        for (name, value) in headers.sorted(by: { $0.key < $1.key }) {
            head += "\(name): \(value)\r\n"
        }
        head += "\r\n"
        var payload = Data(head.utf8)
        payload.append(reply.body)
        payload.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress else { return }
            var sent = 0
            while sent < rawBuffer.count {
                let written = send(socket, baseAddress.advanced(by: sent), rawBuffer.count - sent, 0)
                guard written > 0 else { return }
                sent += written
            }
        }
    }
}
