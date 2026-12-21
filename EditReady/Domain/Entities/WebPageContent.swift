import Foundation

nonisolated struct WebPageContent: Equatable, Sendable {
    let url: URL
    let title: String
    let summary: String
    let brandColors: [String]
    let imageURLs: [URL]
    let text: String
}

nonisolated struct FetchedWebPage: Equatable, Sendable {
    let content: WebPageContent
    let imageFiles: [URL]
    let failedImageCount: Int
}

nonisolated enum WebPageLinkError: LocalizedError, Equatable {
    case invalidLink
    case requestFailed(statusCode: Int)
    case unreadablePage
    case unavailable

    var errorDescription: String? {
        switch self {
        case .invalidLink:
            return "Paste a full http or https link."
        case .requestFailed(let statusCode):
            return "The page request failed with status \(statusCode)."
        case .unreadablePage:
            return "The page could not be read as text."
        case .unavailable:
            return "Link ingestion is not available here."
        }
    }
}
