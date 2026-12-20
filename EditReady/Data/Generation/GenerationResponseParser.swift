import Foundation

nonisolated enum GenerationResponseParser {
    private static let mediaExtensions: [GenerationCapability: Set<String>] = [
        .video: ["mp4", "mov", "webm", "m4v"],
        .image: ["png", "jpg", "jpeg", "webp", "gif"],
        .music: ["mp3", "wav", "m4a", "ogg", "flac", "aac"],
        .speech: ["mp3", "wav", "m4a", "ogg", "flac", "aac", "aiff"]
    ]

    private static let defaultExtensions: [GenerationCapability: String] = [
        .video: "mp4",
        .image: "png",
        .music: "mp3",
        .speech: "mp3"
    ]

    static func detail(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return object["detail"] as? String ?? object["error"] as? String
    }

    static func artifactURL(from data: Data, capability: GenerationCapability) throws -> URL {
        guard let object = try? JSONSerialization.jsonObject(with: data) else {
            throw AgentGenerationError.invalidResponse
        }
        let candidates = urlStrings(in: object).compactMap { URL(string: $0) }
        let allowedExtensions = mediaExtensions[capability] ?? []
        if let matching = candidates.first(where: { allowedExtensions.contains(fileExtension(of: $0)) }) {
            return matching
        }
        if let first = candidates.first {
            return first
        }
        if let detail = detail(from: data) {
            throw AgentGenerationError.generationFailed(detail: detail)
        }
        throw AgentGenerationError.noArtifactURL
    }

    static func fileExtension(
        for capability: GenerationCapability,
        remoteURL: URL,
        contentType: String? = nil
    ) -> String {
        let remoteExtension = fileExtension(of: remoteURL)
        let allowedExtensions = mediaExtensions[capability] ?? []
        if !remoteExtension.isEmpty, allowedExtensions.contains(remoteExtension) {
            return remoteExtension
        }
        if let contentType,
           let mapped = fileExtension(forContentType: contentType),
           allowedExtensions.contains(mapped) {
            return mapped
        }
        return defaultExtensions[capability] ?? "dat"
    }

    private static func fileExtension(forContentType contentType: String) -> String? {
        let mimeType = contentType
            .split(separator: ";")
            .first?
            .trimmingCharacters(in: .whitespaces)
            .lowercased()
        switch mimeType {
        case "video/mp4": return "mp4"
        case "video/quicktime": return "mov"
        case "video/webm": return "webm"
        case "image/png": return "png"
        case "image/jpeg": return "jpg"
        case "image/webp": return "webp"
        case "image/gif": return "gif"
        case "audio/mpeg": return "mp3"
        case "audio/wav", "audio/x-wav": return "wav"
        case "audio/mp4", "audio/x-m4a": return "m4a"
        case "audio/ogg": return "ogg"
        case "audio/flac": return "flac"
        case "audio/aac": return "aac"
        case "audio/aiff": return "aiff"
        default: return nil
        }
    }

    private static func fileExtension(of url: URL) -> String {
        url.pathExtension.lowercased()
    }

    private static func urlStrings(in value: Any) -> [String] {
        if let dictionary = value as? [String: Any] {
            var found: [String] = []
            for key in dictionary.keys.sorted() {
                guard let entry = dictionary[key] else { continue }
                if key.lowercased().contains("url"), let string = entry as? String {
                    found.append(string)
                }
                found.append(contentsOf: urlStrings(in: entry))
            }
            return found
        }
        if let array = value as? [Any] {
            return array.flatMap { urlStrings(in: $0) }
        }
        return []
    }
}
