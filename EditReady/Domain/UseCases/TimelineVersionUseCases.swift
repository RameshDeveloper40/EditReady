import Foundation

nonisolated enum CheckpointNameError: LocalizedError, Equatable {
    case empty

    var errorDescription: String? {
        switch self {
        case .empty:
            return "Checkpoint name cannot be empty."
        }
    }
}

nonisolated struct CreateCheckpointUseCase {
    static let maximumLength = 80

    func execute(proposedName: String) throws -> String {
        let trimmedName = proposedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { throw CheckpointNameError.empty }
        return String(trimmedName.prefix(Self.maximumLength))
    }
}

nonisolated struct PruneAutomaticVersionsUseCase {
    static let maximumAutomaticVersions = 20

    func execute(versions: [TimelineVersion]) -> [UUID] {
        let automaticVersions = versions
            .filter { $0.kind == .automatic }
            .sorted(by: Self.isOlder)
        let excessCount = automaticVersions.count - Self.maximumAutomaticVersions
        guard excessCount > 0 else { return [] }
        return automaticVersions.prefix(excessCount).map(\.id)
    }

    private static func isOlder(_ lhs: TimelineVersion, _ rhs: TimelineVersion) -> Bool {
        if lhs.createdAt != rhs.createdAt {
            return lhs.createdAt < rhs.createdAt
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}
