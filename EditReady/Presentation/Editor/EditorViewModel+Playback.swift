import AppKit
import AVFoundation
import Foundation

extension EditorViewModel {
    func togglePlayback() {
        guard !timeline.isEmpty else {
            isPlaying = false
            return
        }
        if player.rate > 0 {
            player.pause()
        } else {
            if playheadSeconds >= timeline.duration - 0.01 {
                seek(to: 0)
            }
            player.play()
        }
        isPlaying = player.rate > 0
    }

    func seek(to seconds: Double) {
        let clamped = min(max(0, seconds), timeline.duration)
        playheadSeconds = clamped
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600))
    }

    func skip(by seconds: Double) {
        seek(to: playheadSeconds + seconds)
    }

    func toggleCaptions() {
        setCaptionsVisible(!isShowingCaptions)
    }

    @discardableResult
    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome {
        isShowingCaptions = visible
        return .performed
    }

    func installTimeObserver() {
        guard timeObserver == nil else { return }
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.05, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            guard let viewModel = self else { return }
            Task { @MainActor in
                guard time.seconds.isFinite else { return }
                viewModel.playheadSeconds = time.seconds
                viewModel.isPlaying = viewModel.player.rate > 0
            }
        }
    }
}
