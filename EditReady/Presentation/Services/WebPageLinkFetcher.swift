import Foundation

protocol WebPageLinkFetcher {
    func fetchPage(from link: URL) async throws -> FetchedWebPage
}

nonisolated struct UnavailableWebPageLinkFetcher: WebPageLinkFetcher {
    func fetchPage(from link: URL) async throws -> FetchedWebPage {
        throw WebPageLinkError.unavailable
    }
}
