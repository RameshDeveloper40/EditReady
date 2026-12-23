import Foundation
import Testing
@testable import EditReady

nonisolated final class StubURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        if url.path == "/plain-response" {
            let response = URLResponse(
                url: url,
                mimeType: nil,
                expectedContentLength: 0,
                textEncodingName: nil
            )
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        } else {
            let response = HTTPURLResponse(
                url: url,
                statusCode: 200,
                httpVersion: "HTTP/1.1",
                headerFields: ["X-Test": "yes"]
            )!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data("payload".utf8))
        }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@Suite("URL session HTTP data client")
struct URLSessionHTTPDataClientTests {
    private func makeClient() -> URLSessionHTTPDataClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSessionHTTPDataClient(session: URLSession(configuration: configuration))
    }

    @Test func returnsBodyAndHTTPResponse() async throws {
        let (data, response) = try await makeClient()
            .data(for: URLRequest(url: URL(string: "https://example.com/json")!))

        #expect(data == Data("payload".utf8))
        #expect(response.statusCode == 200)
        #expect(response.value(forHTTPHeaderField: "X-Test") == "yes")
    }

    @Test func nonHTTPResponseThrowsInvalidResponse() async {
        await #expect(throws: AgentGenerationError.invalidResponse) {
            _ = try await makeClient()
                .data(for: URLRequest(url: URL(string: "https://example.com/plain-response")!))
        }
    }
}
