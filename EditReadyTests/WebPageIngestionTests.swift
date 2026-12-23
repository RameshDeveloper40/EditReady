import Foundation
import Testing
@testable import EditReady

@MainActor
final class StubWebPageLinkFetcher: WebPageLinkFetcher {
    var page: FetchedWebPage?
    var error: Error?
    private(set) var requestedLinks: [URL] = []

    func fetchPage(from link: URL) async throws -> FetchedWebPage {
        requestedLinks.append(link)
        if let error { throw error }
        guard let page else { throw WebPageLinkError.unreadablePage }
        return page
    }
}

private let sampleHTML = """
<html><head>
<title>Acme &amp; Co</title>
<meta name="description" content="Best widgets">
<meta property="og:image" content="/images/hero.png">
<meta name="theme-color" content="#1A2B3C">
<style>body { color: #ff0000; }</style>
<script>const token = "#123456";</script>
</head><body>
<h1>Hello</h1>
<img src="https://cdn.example.com/logo.png">
<img src="/images/second.png">
</body></html>
"""

@Suite("Web page parsing")
struct WebPageParsingTests {
    private let baseURL = URL(string: "https://acme.example.com/product")!

    @Test func parsesTitleSummaryImagesAndColors() {
        let content = ParseWebPageUseCase().execute(html: sampleHTML, baseURL: baseURL)

        #expect(content.title == "Acme & Co")
        #expect(content.summary == "Best widgets")
        #expect(content.brandColors.first == "#1a2b3c")
        #expect(!content.brandColors.contains("#123456"))
        #expect(content.imageURLs == [
            URL(string: "https://acme.example.com/images/hero.png")!,
            URL(string: "https://cdn.example.com/logo.png")!,
            URL(string: "https://acme.example.com/images/second.png")!
        ])
    }

    @Test func brandColorsPickUpVisibleHexColors() {
        let html = #"<body><p>Palette #00ff00 and #00ff00 again</p></body>"#

        let content = ParseWebPageUseCase().execute(html: html, baseURL: baseURL)

        #expect(content.brandColors == ["#00ff00"])
    }

    @Test func linkErrorsDescribeThemselves() {
        #expect(WebPageLinkError.invalidLink.errorDescription == "Paste a full http or https link.")
        #expect(
            WebPageLinkError.requestFailed(statusCode: 503).errorDescription
                == "The page request failed with status 503."
        )
        #expect(WebPageLinkError.unreadablePage.errorDescription == "The page could not be read as text.")
        #expect(WebPageLinkError.unavailable.errorDescription == "Link ingestion is not available here.")
    }

    @Test func textDropsMarkupScriptsAndEntities() {
        let content = ParseWebPageUseCase().execute(html: sampleHTML, baseURL: baseURL)

        #expect(content.text.contains("Hello"))
        #expect(!content.text.contains("token"))
        #expect(!content.text.contains("<h1>"))
        #expect(!content.text.contains("&amp;"))
    }

    @Test func limitsImageCount() {
        let html = (1...8).map { "<img src=\"/image-\($0).png\">" }.joined()
        let content = ParseWebPageUseCase(maximumImages: 3).execute(html: html, baseURL: baseURL)

        #expect(content.imageURLs.count == 3)
    }

    @Test func fallsBackToHostWhenTitleIsMissing() {
        let content = ParseWebPageUseCase().execute(html: "<p>No title</p>", baseURL: baseURL)

        #expect(content.title == "acme.example.com")
    }
}

@Suite("Web page link fetching")
struct WebPageLinkFetchingTests {
    @Test func rejectsNonHTTPLinks() async {
        let fetcher = HTTPWebPageLinkFetcher(httpClient: StubHTTPDataClient())

        await #expect(throws: WebPageLinkError.invalidLink) {
            try await fetcher.fetchPage(from: URL(string: "ftp://acme.example.com/file")!)
        }
    }

    @Test func reportsHTTPFailure() async {
        let client = StubHTTPDataClient()
        client.enqueue(data: Data(), statusCode: 500)
        let fetcher = HTTPWebPageLinkFetcher(httpClient: client)

        await #expect(throws: WebPageLinkError.requestFailed(statusCode: 500)) {
            try await fetcher.fetchPage(from: URL(string: "https://acme.example.com")!)
        }
    }

    @Test func downloadsImagesAndCountsFailures() async throws {
        let client = StubHTTPDataClient()
        client.enqueue(data: Data(sampleHTML.utf8))
        client.enqueue(data: Data([0x89, 0x50]), statusCode: 200)
        client.enqueue(data: Data(), statusCode: 404)
        client.enqueue(data: Data([1, 2, 3]), statusCode: 200)
        let fetcher = HTTPWebPageLinkFetcher(httpClient: client)

        let page = try await fetcher.fetchPage(from: URL(string: "https://acme.example.com/product")!)
        defer { page.imageFiles.forEach { try? FileManager.default.removeItem(at: $0) } }

        #expect(page.content.title == "Acme & Co")
        #expect(page.imageFiles.count == 2)
        #expect(page.failedImageCount == 1)
        #expect(page.imageFiles.allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
    }
}

@Suite("Agent link ingestion")
@MainActor
struct AgentLinkIngestionTests {
    private func makeChat(
        editor: EditorViewModel,
        fetcher: StubWebPageLinkFetcher
    ) -> AgentChatViewModel {
        AgentChatViewModel(
            editor: editor,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: StubAgentInterpreterFactory(),
            linkFetcher: fetcher
        )
    }

    @Test func ingestingLinkImportsAssetsAttachesReferenceAndReports() async {
        let harness = TestHarness()
        let fetcher = StubWebPageLinkFetcher()
        fetcher.page = FetchedWebPage(
            content: WebPageContent(
                url: URL(string: "https://acme.example.com")!,
                title: "Acme",
                summary: "Widgets for everyone",
                brandColors: ["#101010"],
                imageURLs: [],
                text: ""
            ),
            imageFiles: [URL(fileURLWithPath: "/tmp/hero.png")],
            failedImageCount: 1
        )
        let editor = harness.makeViewModel()
        let chat = makeChat(editor: editor, fetcher: fetcher)
        chat.linkDraft = "https://acme.example.com"

        await chat.ingestLink()

        #expect(fetcher.requestedLinks == [URL(string: "https://acme.example.com")!])
        #expect(editor.assets.count == 1)
        #expect(chat.attachedReferences.contains { reference in
            if case .link = reference { return true }
            return false
        })
        #expect(chat.linkDraft.isEmpty)
        let reply = chat.messages.last?.text ?? ""
        #expect(reply.contains("Acme"))
        #expect(reply.contains("Added 1 image to the media pool."))
        #expect(reply.contains("1 image could not be downloaded."))
        #expect(reply.contains("#101010"))
        #expect(reply.contains("Widgets for everyone"))
        editor.tearDown()
    }

    @Test func fetchFailureIsReportedAndNothingIsImported() async {
        let harness = TestHarness()
        let fetcher = StubWebPageLinkFetcher()
        fetcher.error = WebPageLinkError.requestFailed(statusCode: 404)
        let editor = harness.makeViewModel()
        let chat = makeChat(editor: editor, fetcher: fetcher)
        chat.linkDraft = "https://acme.example.com/missing"

        await chat.ingestLink()

        #expect(chat.linkError == "The page request failed with status 404.")
        #expect(editor.assets.isEmpty)
        #expect(chat.attachedReferences.isEmpty)
        #expect(chat.messages.count == 1)
        editor.tearDown()
    }

    @Test func invalidLinkIsRejectedBeforeFetching() async {
        let harness = TestHarness()
        let fetcher = StubWebPageLinkFetcher()
        let editor = harness.makeViewModel()
        let chat = makeChat(editor: editor, fetcher: fetcher)
        chat.linkDraft = "notaurl"

        await chat.ingestLink()

        #expect(chat.linkError == "Paste a full http or https link.")
        #expect(fetcher.requestedLinks.isEmpty)
        editor.tearDown()
    }

    @Test func unavailableFetcherReportsHonestly() async {
        let harness = TestHarness()
        let editor = harness.makeViewModel()
        let chat = AgentChatViewModel(
            editor: editor,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: StubAgentInterpreterFactory()
        )
        chat.linkDraft = "https://acme.example.com"

        await chat.ingestLink()

        #expect(chat.linkError == "Link ingestion is not available here.")
        editor.tearDown()
    }

    private func makeDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: "AgentLinkIngestionTests-\(UUID().uuidString)") ?? .standard
        defaults.removePersistentDomain(forName: "AgentLinkIngestionTests")
        return defaults
    }
}
