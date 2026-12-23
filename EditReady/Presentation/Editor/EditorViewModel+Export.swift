import Foundation

extension EditorViewModel {
    func startExport(to url: URL, includeCaptions: Bool) {
        exportTask?.cancel()
        exportTask = Task {
            await exportVideo(to: url, captions: includeCaptions ? captionCues : [])
        }
    }

    func cancelExport() {
        exportTask?.cancel()
        exportTask = nil
        cancelActiveExport()
        exportState = .idle
    }

    func exportVideo(to url: URL) async {
        await exportVideo(to: url, captions: [])
    }

    func exportVideoWithCaptions(to url: URL) async {
        await exportVideo(to: url, captions: captionCues)
    }

    private func exportVideo(to url: URL, captions: [CaptionCue]) async {
        guard !timeline.isEmpty else {
            errorMessage = "Add clips to the timeline before exporting."
            return
        }
        exportState = .exporting
        do {
            let finishedURL = try await exportService.export(timeline: timeline, captions: captions, captionStyles: captionStyleSettings, range: effectiveExportRange, target: exportTarget, canvas: canvas, to: url)
            guard !Task.isCancelled else {
                exportState = .idle
                return
            }
            setExportState(.finished(finishedURL))
            reportIfExportMissedTarget(finishedURL, target: exportTarget)
        } catch {
            guard !Task.isCancelled else {
                exportState = .idle
                return
            }
            exportState = .failed(error.localizedDescription)
            present(error)
        }
        exportTask = nil
    }

    func exportCaptions(to url: URL) async {
        guard !captionCues.isEmpty else {
            errorMessage = "No captions yet. Transcribe a clip first."
            return
        }
        let rangedTimeline = timeline.trimmed(to: effectiveExportRange)
        let cues = GenerateCaptionsUseCase().execute(timeline: rangedTimeline, transcripts: transcripts)
        do {
            try await documentExportService.write(FormatSRTUseCase().execute(cues), to: url)
        } catch {
            present(error)
        }
    }

    func exportEDL(to url: URL) async {
        guard !timeline.isEmpty else {
            errorMessage = "Add clips to the timeline before exporting."
            return
        }
        let frameRate = timeline.clips
            .compactMap { clip in assets.first { $0.id == clip.assetID }?.frameRate }
            .first ?? 30
        let edl = GenerateEDLUseCase().execute(
            timeline: timeline.trimmed(to: effectiveExportRange),
            assets: assets,
            frameRate: frameRate
        )
        do {
            try await documentExportService.write(edl, to: url)
        } catch {
            present(error)
        }
    }


}
