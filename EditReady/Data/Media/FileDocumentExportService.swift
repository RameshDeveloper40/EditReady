import Foundation

struct FileDocumentExportService: DocumentExportService {
    func write(_ text: String, to url: URL) async throws {
        try text.write(to: url, atomically: true, encoding: .utf8)
    }
}
