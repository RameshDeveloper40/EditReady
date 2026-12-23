import Foundation
import Testing
@testable import EditReady

@Suite("MCP HTTP request parser")
struct MCPHTTPRequestParserTests {
    private func data(_ text: String) -> Data {
        Data(text.utf8)
    }

    @Test func incompleteHeadersNeedMoreData() {
        #expect(MCPHTTPRequestParser.parse(data("POST /mcp HTTP/1.1\r\nHost: local")) == .needMoreData)
        #expect(MCPHTTPRequestParser.parse(Data()) == .needMoreData)
    }

    @Test func oversizedHeadersFail() {
        let oversized = Data(repeating: 65, count: MCPHTTPRequestParser.maximumBodyBytes + 65_536 + 1)

        #expect(MCPHTTPRequestParser.parse(oversized) == .failure("Request headers too large."))
    }

    @Test func headersAtTheSizeLimitStillNeedMoreData() {
        let atLimit = Data(repeating: 65, count: MCPHTTPRequestParser.maximumBodyBytes + 65_536)

        #expect(MCPHTTPRequestParser.parse(atLimit) == .needMoreData)
    }

    @Test func malformedHeadersFail() {
        var invalidUTF8 = Data([0xFF, 0xFE])
        invalidUTF8.append(data("\r\n\r\n"))

        #expect(MCPHTTPRequestParser.parse(invalidUTF8) == .failure("Malformed request headers."))
    }

    @Test func malformedRequestLineFails() {
        #expect(MCPHTTPRequestParser.parse(data("POST\r\n\r\n")) == .failure("Malformed request line."))
    }

    @Test func negativeContentLengthFails() {
        #expect(
            MCPHTTPRequestParser.parse(data("POST /mcp HTTP/1.1\r\nContent-Length: -5\r\n\r\n"))
                == .failure("Request body too large.")
        )
    }

    @Test func bodyOverTheLimitFails() {
        let request = "POST /mcp HTTP/1.1\r\nContent-Length: \(MCPHTTPRequestParser.maximumBodyBytes + 1)\r\n\r\n"

        #expect(MCPHTTPRequestParser.parse(data(request)) == .failure("Request body too large."))
    }

    @Test func incompleteBodyNeedsMoreData() {
        #expect(
            MCPHTTPRequestParser.parse(data("POST /mcp HTTP/1.1\r\nContent-Length: 5\r\n\r\nab"))
                == .needMoreData
        )
    }

    @Test func completeRequestCarriesMethodPathHeadersAndBody() {
        let request = """
        POST /mcp HTTP/1.1\r
        Host: localhost\r
        CONTENT-TYPE: application/json\r
        X-No-Colon\r
        Content-Length: 2\r
        \r
        hi
        """

        #expect(
            MCPHTTPRequestParser.parse(data(request))
                == .complete(
                    MCPHTTPRequest(
                        method: "POST",
                        path: "/mcp",
                        headers: [
                            "host": "localhost",
                            "content-type": "application/json",
                            "content-length": "2"
                        ],
                        body: data("hi")
                    )
                )
        )
    }

    @Test func nonNumericContentLengthMeansNoBody() {
        let result = MCPHTTPRequestParser.parse(data("GET /health HTTP/1.1\r\nContent-Length: many\r\n\r\n"))

        #expect(
            result == .complete(
                MCPHTTPRequest(
                    method: "GET",
                    path: "/health",
                    headers: ["content-length": "many"],
                    body: Data()
                )
            )
        )
    }
}

@Suite("MCP HTTP server lifecycle")
@MainActor
struct MCPHTTPServerLifecycleTests {
    @Test func startReportsARunningServerAndStopResetsIt() throws {
        let server = MCPHTTPServer()
        #expect(!server.isRunning)
        #expect(server.port == 0)

        let port = try server.start(port: 0) { _ in
            .plainText("ok", status: 200, reason: "OK")
        }

        #expect(port > 0)
        #expect(server.isRunning)
        #expect(server.port == port)

        server.stop()
        #expect(!server.isRunning)
        #expect(server.port == 0)

        server.stop()
        #expect(!server.isRunning)
    }

    @Test func secondServerOnTheSamePortFailsToBind() throws {
        let first = MCPHTTPServer()
        let port = try first.start(port: 0) { _ in .plainText("ok", status: 200, reason: "OK") }
        defer { first.stop() }
        let second = MCPHTTPServer()
        defer { second.stop() }

        #expect(throws: MCPHTTPServerError.bindFailed) {
            _ = try second.start(port: port) { _ in .plainText("ok", status: 200, reason: "OK") }
        }
        #expect(!second.isRunning)
    }

    @Test func writingToAClosedSocketReturnsQuietly() {
        MCPConnectionLoop.write(.plainText("gone", status: 400, reason: "Bad Request"), to: -1)
    }

    @Test func serverErrorsDescribeThemselves() {
        #expect(
            MCPHTTPServerError.socketCreationFailed.errorDescription
                == "Could not create the MCP server socket."
        )
        #expect(
            MCPHTTPServerError.bindFailed.errorDescription
                == "Could not bind the MCP server to the requested port."
        )
        #expect(
            MCPHTTPServerError.listenFailed.errorDescription
                == "Could not start listening for MCP clients."
        )
    }
}
