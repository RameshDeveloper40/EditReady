import Foundation

struct HTTPWebPageLinkFetcher: WebPageLinkFetcher {
    var httpClient: any HTTPDataClient
    var maximumImages = 5

    func fetchPage(from link: URL) async throws -> FetchedWebPage {
        guard let scheme = link.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              link.host() != nil else {
            throw WebPageLinkError.invalidLink
        }
        var request = URLRequest(url: link)
        request.timeoutInterval = 20
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        let (data, response) = try await httpClient.data(for: request)
        guard (200...299).contains(response.statusCode) else {
            throw WebPageLinkError.requestFailed(statusCode: response.statusCode)
        }
        guard let html = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1) else {
            throw WebPageLinkError.unreadablePage
        }

        var parser = ParseWebPageUseCase()
        parser.maximumImages = maximumImages
        let content = parser.execute(html: html, baseURL: link)

        var imageFiles: [URL] = []
        var failedImageCount = 0
        for imageURL in content.imageURLs {
            do {
                imageFiles.append(try await download(imageURL))
            } catch {
                failedImageCount += 1
            }
        }
        return FetchedWebPage(
            content: content,
            imageFiles: imageFiles,
            failedImageCount: failedImageCount
        )
    }

    private func download(_ url: URL) async throws -> URL {
        let (data, response) = try await httpClient.data(for: URLRequest(url: url))
        guard (200...299).contains(response.statusCode), !data.isEmpty else {
            throw WebPageLinkError.requestFailed(statusCode: response.statusCode)
        }
        let fileExtension = url.pathExtension.isEmpty ? "png" : url.pathExtension
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("web-link-\(UUID().uuidString)")
            .appendingPathExtension(fileExtension)
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }
}
