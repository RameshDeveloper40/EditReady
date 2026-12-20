import Foundation

extension EditorViewModel {
    var captionSources: [MediaAsset] {
        assets.filter { transcripts[$0.id] != nil }
    }

    func updateCaptionStyle(_ style: CaptionStyle, for sourceID: UUID?) async {
        var updated = captionStyleSettings
        updated.setStyle(style, for: sourceID)
        await persistCaptionStyles(updated)
    }

    func resetCaptionStyle(for sourceID: UUID?) async {
        var updated = captionStyleSettings
        updated.resetStyle(for: sourceID)
        await persistCaptionStyles(updated)
    }

    private func persistCaptionStyles(_ settings: CaptionStyleSettings) async {
        do {
            let saved = try await saveCaptionStylesUseCase.execute(settings)
            editCaptionStyleSettings { $0 = saved }
        } catch {
            present(error)
        }
    }
}
