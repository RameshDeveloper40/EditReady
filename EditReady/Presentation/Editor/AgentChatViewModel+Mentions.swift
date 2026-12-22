import Foundation

extension AgentChatViewModel {
    func resolveMentions(in text: String, candidates: [AgentMention]) throws -> String {
        var resolved = text
        var matchedReferences: [AgentReference] = []
        for candidate in candidates.sorted(by: { $0.label.count > $1.label.count }) {
            let token = "@\(candidate.label)"
            while let range = resolved.range(of: token) {
                resolved.replaceSubrange(range, with: candidate.label)
                matchedReferences.append(candidate.reference)
            }
        }
        if let leftover = Self.firstUnresolvedMention(in: resolved) {
            throw AgentMentionError.unknownMention("@\(leftover)")
        }
        attachReferences(matchedReferences)
        return resolved
    }

    static func firstUnresolvedMention(in text: String) -> String? {
        guard let atIndex = text.firstIndex(of: "@") else { return nil }
        let remainder = text[text.index(after: atIndex)...]
        let token = remainder.prefix { !$0.isWhitespace && $0 != "@" }
        return token.isEmpty ? nil : String(token)
    }

    func attachReferences(_ references: [AgentReference]) {
        for reference in references where !attachedReferences.contains(where: { $0.id == reference.id }) {
            guard attachedReferences.count < Self.maximumReferenceCount else { break }
            attachedReferences.append(reference)
        }
    }

    func removeReference(id: String) {
        attachedReferences.removeAll { $0.id == id }
    }
}
