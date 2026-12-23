import Foundation
import Testing
@testable import EditReady

@Suite("Security scoped bookmarks")
struct SecurityScopedBookmarksTests {
    @Test func bookmarkRoundTripsAFileURL() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("media.mov")
        try Data("media".utf8).write(to: fileURL)

        let bookmark = try SecurityScopedBookmarks.makeBookmark(for: fileURL)
        let resolved = try SecurityScopedBookmarks.resolve(bookmark)

        #expect(
            resolved.resolvingSymlinksInPath().standardizedFileURL
                == fileURL.resolvingSymlinksInPath().standardizedFileURL
        )
    }

    @Test func resolvingGarbageThrows() {
        #expect(throws: (any Error).self) {
            _ = try SecurityScopedBookmarks.resolve(Data("not a bookmark".utf8))
        }
    }

    @Test
    func mediaAccessErrorsExplainThemselves() {
        #expect(
            MediaAccessError.missingAsset.errorDescription
                == "The media file is no longer available in the library."
        )
        #expect(
            MediaAccessError.unreadableMedia.errorDescription
                == "The media file could not be read. Re-import it and try again."
        )
    }
}
