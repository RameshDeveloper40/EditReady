import Foundation

enum MediaAccessError: LocalizedError {
    case missingAsset
    case unreadableMedia

    var errorDescription: String? {
        switch self {
        case .missingAsset:
            return "The media file is no longer available in the library."
        case .unreadableMedia:
            return "The media file could not be read. Re-import it and try again."
        }
    }
}

enum SecurityScopedBookmarks {
    static func makeBookmark(for url: URL) throws -> Data {
        try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    static func resolve(_ data: Data) throws -> URL {
        var isStale = false
        return try URL(
            resolvingBookmarkData: data,
            options: [.withSecurityScope, .withoutUI],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
    }
}
