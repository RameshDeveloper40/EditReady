import Foundation
import Observation

nonisolated enum GenerationPhase: Equatable {
    case idle
    case running(GenerationCapability)
    case finished(String)
    case cancelled
    case failed(String)

    var isRunning: Bool {
        if case .running = self { return true }
        return false
    }
}

@Observable
final class GenerationPanelState {
    var prompt = ""
    var savedSpeechScript: String?
    var voiceIdentifier = ""
    var capability: GenerationCapability = .video
    var selectedProviderName: String?
    var configuration = GenerationConfiguration.empty
    var phase: GenerationPhase = .idle
    var isShowingSettings = false
    var errorMessage: String?
    var approvalPolicy = GenerationApprovalPolicy()
    var pendingApproval: GenerationApprovalRequest?
}
