import AVFoundation
import Foundation

extension EditorViewModel {
    func load() async {
        var projectLoadError: Error?
        do {
            let project = try await loadProjectUseCase.execute()
            projectName = project.name
            canvas = project.canvas
            captionStyleSettings = project.captionStyles
            assets = project.media
            timelines = project.timelines
            activeTimelineID = project.activeTimelineID
        } catch {
            projectLoadError = error
        }
        installTimeObserver()
        await loadTranscripts()
        await loadExportRangeMarkers()
        await loadVersions()
        await loadShortcutSettings()
        await loadExportHistory()
        await refreshPreview()
        await loadThumbnails(for: assets)
        await loadWaveforms(for: assets)
        if let projectLoadError {
            present(projectLoadError)
        }
    }

    func newProject() async {
        recordHistory()
        editTimeline { $0 = .empty }
        transcripts = [:]
        transcriptAssetID = nil
        isShowingCaptions = false
        player.replaceCurrentItem(with: nil)
        do {
            projectName = try await renameProjectUseCase.execute(RenameProjectUseCase.defaultName)
        } catch {
            present(error)
        }
        await persistAndRefresh()
    }

    func renameProject(to proposedName: String) async {
        do {
            projectName = try await renameProjectUseCase.execute(proposedName)
        } catch {
            present(error)
        }
    }

    func setCanvas(_ preset: CanvasPreset) async {
        do {
            canvas = try await saveCanvasUseCase.execute(preset.canvasSize)
            await refreshPreview()
        } catch {
            present(error)
        }
    }
}
