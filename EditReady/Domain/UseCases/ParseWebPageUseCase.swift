import Foundation

nonisolated struct ParseWebPageUseCase {
    var maximumImages = 5
    var maximumBrandColors = 5
    var maximumTextLength = 2000

    func execute(html: String, baseURL: URL) -> WebPageContent {
        let visibleHTML = withoutScriptsAndStyles(html)
        let title = metaContent(["og:title"], in: html)
            ?? firstMatch(#"<title[^>]*>(.*?)</title>"#, in: html)
            ?? baseURL.host()
            ?? baseURL.absoluteString
        let summary = metaContent(["description", "og:description"], in: html) ?? ""

        var brandColors: [String] = []
        if let themeColor = metaContent(["theme-color"], in: html),
           Self.isHexColor(themeColor) {
            brandColors.append(themeColor.lowercased())
        }
        for color in matches(#"#[0-9a-fA-F]{6}\b"#, in: visibleHTML).map({ $0.lowercased() }) {
            guard brandColors.count < maximumBrandColors else { break }
            if !brandColors.contains(color) {
                brandColors.append(color)
            }
        }

        let imageCandidates = [metaContent(["og:image"], in: html)].compactMap { $0 }
            + matches(#"<link[^>]+rel=["'][^"']*icon[^"']*["'][^>]*href=["']([^"']+)["']"#, in: html, captureGroup: 1)
            + matches(#"<img[^>]+src=["']([^"']+)["']"#, in: html, captureGroup: 1)
        var imageURLs: [URL] = []
        for candidate in imageCandidates where imageURLs.count < maximumImages {
            guard let url = URL(string: candidate, relativeTo: baseURL)?.absoluteURL,
                  !imageURLs.contains(url) else { continue }
            imageURLs.append(url)
        }

        return WebPageContent(
            url: baseURL,
            title: decoded(title).trimmingCharacters(in: .whitespacesAndNewlines),
            summary: decoded(summary).trimmingCharacters(in: .whitespacesAndNewlines),
            brandColors: brandColors,
            imageURLs: imageURLs,
            text: String(plainText(from: visibleHTML).prefix(maximumTextLength))
        )
    }

    private func withoutScriptsAndStyles(_ html: String) -> String {
        let withoutScripts = replacing(#"<script[^>]*>.*?</script>"#, in: html, with: " ")
        return replacing(#"<style[^>]*>.*?</style>"#, in: withoutScripts, with: " ")
    }

    private func metaContent(_ names: [String], in html: String) -> String? {
        for name in names {
            let escaped = NSRegularExpression.escapedPattern(for: name)
            let forward = #"<meta[^>]+(?:name|property)=["']"# + escaped + #"["'][^>]*content=["']([^"']*)["']"#
            let backward = #"<meta[^>]+content=["']([^"']*)["'][^>]*(?:name|property)=["']"# + escaped + #"["']"#
            if let value = firstMatch(forward, in: html, captureGroup: 1)
                ?? firstMatch(backward, in: html, captureGroup: 1) {
                return value
            }
        }
        return nil
    }

    private func plainText(from html: String) -> String {
        var text = replacing(#"<script[^>]*>.*?</script>"#, in: html, with: " ")
        text = replacing(#"<style[^>]*>.*?</style>"#, in: text, with: " ")
        text = replacing(#"<[^>]+>"#, in: text, with: " ")
        return decoded(text)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    private func decoded(_ text: String) -> String {
        let entities = [
            ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""),
            ("&#39;", "'"), ("&apos;", "'"), ("&nbsp;", " ")
        ]
        var result = text
        for (entity, replacement) in entities {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }
        return result
    }

    private func firstMatch(_ pattern: String, in text: String, captureGroup: Int = 1) -> String? {
        matches(pattern, in: text, captureGroup: captureGroup).first
    }

    private func matches(_ pattern: String, in text: String, captureGroup: Int = 0) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard captureGroup < match.numberOfRanges,
                  let matchRange = Range(match.range(at: captureGroup), in: text) else { return nil }
            return String(text[matchRange])
        }
    }

    private func replacing(_ pattern: String, in text: String, with template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return text
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: template)
    }

    private static func isHexColor(_ value: String) -> Bool {
        value.range(of: #"^#[0-9a-fA-F]{3,8}$"#, options: .regularExpression) != nil
    }
}
