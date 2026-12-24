import AVFoundation
import CoreVideo
import Foundation
import Speech
import SwiftData
import Testing
@testable import EditReady

private struct MediaTestError: Error {}

@MainActor
final class PipelineMediaLibrary: MediaLibraryRepository {
    let mediaURL: URL

    init(mediaURL: URL) {
        self.mediaURL = mediaURL
    }

    @MainActor
    func importMedia(from url: URL) async throws -> MediaAsset {
        MediaAsset(name: "Test", duration: 1, kind: .video)
    }

    @MainActor
    func loadMedia() async throws -> [MediaAsset] {
        []
    }

    @MainActor
    func url(for assetID: UUID) async throws -> URL {
        mediaURL
    }

    @MainActor
    func delete(assetID: UUID) async throws {}
}

@Suite("Media pipeline")
@MainActor
struct MediaPipelineTests {
    @Test func compositionPlaybackAndExportProducePlayableMovie() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }

        let mediaLibrary = PipelineMediaLibrary(mediaURL: sourceURL)
        let timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: UUID(),
                    sourceRange: TimeRange(start: 0, duration: 1)
                )
            ]
        )

        let built = try await AVCompositionBuilder(mediaLibrary: mediaLibrary)
            .makeComposition(for: timeline)
        #expect(built.composition.duration.seconds > 0.5)

        let playerItem = try await AVTimelinePlaybackService(mediaLibrary: mediaLibrary)
            .makePlayerItem(for: timeline, canvas: .defaultCanvas)
        #expect(playerItem.asset.duration.seconds > 0.5)

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: outputURL) }

        let writtenURL = try await AVTimelineExportService(mediaLibrary: mediaLibrary)
            .export(timeline: timeline, captions: [], captionStyles: CaptionStyleSettings(), range: nil, target: .quality, canvas: .defaultCanvas, to: outputURL)
        #expect(FileManager.default.fileExists(atPath: writtenURL.path))

        let exportedDuration = try await AVURLAsset(url: writtenURL).load(.duration)
        #expect(abs(exportedDuration.seconds - 1) < 0.3)
    }

    @Test func captionExportProducesMovie() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }

        let mediaLibrary = PipelineMediaLibrary(mediaURL: sourceURL)
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))]
        )
        let captions = [CaptionCue(text: "hello", range: TimeRange(start: 0, duration: 0.5))]
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: outputURL) }

        let writtenURL = try await AVTimelineExportService(mediaLibrary: mediaLibrary)
            .export(timeline: timeline, captions: captions, captionStyles: CaptionStyleSettings(), range: nil, target: .quality, canvas: .defaultCanvas, to: outputURL)
        #expect(FileManager.default.fileExists(atPath: writtenURL.path))
        let exportedDuration = try await AVURLAsset(url: writtenURL).load(.duration)
        #expect(abs(exportedDuration.seconds - 1) < 0.3)
    }

    @Test func thumbnailServiceProducesImageForVideo() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }

        let service = AVMediaThumbnailService(mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL))
        let image = try await service.thumbnail(for: UUID())
        #expect(image != nil)
    }

    @Test func waveformServiceMeasuresAudio() async throws {
        let audioURL = try TestMovieFactory.makeToneAudio()
        defer { try? FileManager.default.removeItem(at: audioURL) }

        let service = AVWaveformService(mediaLibrary: PipelineMediaLibrary(mediaURL: audioURL))
        let peaks = try await service.peaks(for: UUID(), bucketCount: 100)
        #expect(peaks.count == 100)
        #expect((peaks.max() ?? 0) > 0.2)
        #expect(peaks.allSatisfy { $0 >= 0 && $0 <= 1 })
    }

    @Test func waveformServiceReturnsEmptyWithoutAudio() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }

        let service = AVWaveformService(mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL))
        let peaks = try await service.peaks(for: UUID(), bucketCount: 50)
        #expect(peaks.isEmpty)
    }

    @Test func speechPipelineRunsWhenAssetsInstalled() async throws {
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale.current) else { return }
        let probe = SpeechTranscriber(
            locale: locale,
            transcriptionOptions: [],
            reportingOptions: [],
            attributeOptions: [.audioTimeRange]
        )
        guard await AssetInventory.status(forModules: [probe]) == .installed else { return }

        let audioURL = try TestMovieFactory.makeSilentAudio()
        defer { try? FileManager.default.removeItem(at: audioURL) }
        let service = SpeechTranscriptionService(mediaLibrary: PipelineMediaLibrary(mediaURL: audioURL))
        let words = try await service.transcribe(assetID: UUID())
        #expect(words.allSatisfy { $0.sourceRange.duration > 0 })
    }

    @Test func projectSettingsRepositoryRoundTripsName() async throws {
        let container = try ModelContainer(
            for: ProjectSettingsModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let repository = SwiftDataProjectSettingsRepository(modelContext: container.mainContext)
        let initialName = try await repository.loadProjectName()
        #expect(initialName == nil)

        try await repository.saveProjectName("My Film")
        let savedName = try await repository.loadProjectName()
        #expect(savedName == "My Film")

        try await repository.saveProjectName("Renamed Film")
        let renamed = try await repository.loadProjectName()
        #expect(renamed == "Renamed Film")
    }

    @Test func timelineRepositoryRoundTripsThroughSwiftData() async throws {
        let container = try ModelContainer(
            for: MediaAssetModel.self,
            TimelineClipModel.self,
            TimelineAudioClipModel.self,
            TimelineAudioTrackModel.self,
            TimelineOverlayClipModel.self,
            ProjectSettingsModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let repository = SwiftDataTimelineRepository(modelContext: container.mainContext)
        let audioClip = TimelineAudioClip(
            assetID: UUID(),
            sourceRange: TimeRange(start: 0.5, duration: 2),
            timelineStart: 4
        )
        let timeline = Timeline(
            clips: [
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 1, duration: 2)),
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0.5, duration: 1.5))
            ],
            audioTracks: [[audioClip], []]
        )

        try await repository.saveTimelines([timeline])
        let loaded = try await repository.loadTimelines().first ?? Timeline()
        #expect(loaded == timeline)
        #expect(loaded.audioTracks.count == 2)

        try await repository.saveTimelines([.empty])
        let emptied = try await repository.loadTimelines().first ?? Timeline()
        #expect(emptied.isEmpty)
        #expect(emptied.audioTracks == [[]])
    }

    @Test func timelineRepositoryRoundTripsTitles() async throws {
        let container = try ModelContainer(
            for: TimelineClipModel.self,
            TimelineAudioClipModel.self,
            TimelineAudioTrackModel.self,
            TimelineTitleModel.self,
            TimelineOverlayClipModel.self,
            ProjectSettingsModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let repository = SwiftDataTimelineRepository(modelContext: container.mainContext)
        let title = MotionGraphicsTemplate(
            style: .lowerThird,
            headline: "Hello",
            timelineStart: 1,
            duration: 2
        )

        try await repository.saveTimelines([Timeline(titles: [title])])
        let loaded = try await repository.loadTimelines().first ?? Timeline()

        #expect(loaded.titles == [title])
    }

    @Test func failedTimelineSaveKeepsPreviousTimeline() async throws {
        let container = try ModelContainer(
            for: TimelineClipModel.self,
            TimelineAudioClipModel.self,
            TimelineAudioTrackModel.self,
            TimelineTitleModel.self,
            TimelineOverlayClipModel.self,
            ProjectSettingsModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let repository = SwiftDataTimelineRepository(modelContext: container.mainContext)
        let original = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 3))]
        )
        try await repository.saveTimelines([original])

        repository.beforeSave = { throw MediaTestError() }
        let replacement = Timeline(
            clips: [
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1)),
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 1, duration: 1))
            ]
        )
        await #expect(throws: MediaTestError.self) {
            try await repository.saveTimelines([replacement])
        }

        let loaded = try await repository.loadTimelines().first ?? Timeline()
        #expect(loaded == original)

        repository.beforeSave = nil
        try await repository.saveTimelines([replacement])
        #expect(try await repository.loadTimelines().first ?? Timeline() == replacement)
    }

    @Test func mediaLibraryImportsAndResolvesMedia() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }

        let container = try ModelContainer(
            for: MediaAssetModel.self,
            TimelineClipModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let library = SwiftDataMediaLibraryRepository(modelContext: container.mainContext)

        let asset = try await library.importMedia(from: sourceURL)
        #expect(asset.duration > 0.5)
        #expect(asset.kind == .video)

        let resolvedURL = try await library.url(for: asset.id)
        #expect(FileManager.default.fileExists(atPath: resolvedURL.path))

        let loadedAssets = try await library.loadMedia()
        #expect(loadedAssets == [asset])
    }

    @Test func mediaLibraryImportsAudioWithoutAVideoTrack() async throws {
        let audioURL = try TestMovieFactory.makeSilentAudio()
        defer { try? FileManager.default.removeItem(at: audioURL) }

        let container = try ModelContainer(
            for: MediaAssetModel.self,
            TimelineClipModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let library = SwiftDataMediaLibraryRepository(modelContext: container.mainContext)

        let asset = try await library.importMedia(from: audioURL)

        #expect(asset.kind == .audio)
        #expect(asset.frameRate == 30)
    }

    @Test func mediaLibraryDeletesAsset() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }

        let container = try ModelContainer(
            for: MediaAssetModel.self,
            TimelineClipModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let library = SwiftDataMediaLibraryRepository(modelContext: container.mainContext)
        let asset = try await library.importMedia(from: sourceURL)

        try await library.delete(assetID: asset.id)
        let remainingAssets = try await library.loadMedia()
        #expect(remainingAssets.isEmpty)
        await #expect(throws: MediaAccessError.self) {
            _ = try await library.url(for: asset.id)
        }
    }

    @Test func documentExportWritesTextFile() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("txt")
        defer { try? FileManager.default.removeItem(at: url) }

        try await FileDocumentExportService().write("hello", to: url)
        let contents = try String(contentsOf: url, encoding: .utf8)
        #expect(contents == "hello")
    }

    @Test func speechServiceRejectsMediaWithoutAudio() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let service = SpeechTranscriptionService(
            mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL)
        )
        await #expect(throws: TranscriptionError.self) {
            _ = try await service.transcribe(assetID: UUID())
        }
    }
}

@MainActor
enum TestMovieFactory {
    static func makeMovie(
        frameCount: Int = 30,
        fillValue: (Int) -> UInt8 = { _ in 0x40 }
    ) async throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mov")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: 320,
                AVVideoHeightKey: 240
            ]
        )
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: 320,
                kCVPixelBufferHeightKey as String: 240
            ]
        )
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? MediaTestError() }
        writer.startSession(atSourceTime: .zero)

        for frame in 0..<frameCount {
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(for: .milliseconds(5))
            }
            let buffer = try makePixelBuffer(fill: fillValue(frame))
            let time = CMTime(value: Int64(frame), timescale: 30)
            guard adaptor.append(buffer, withPresentationTime: time) else {
                throw writer.error ?? MediaTestError()
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? MediaTestError() }
        return url
    }

    static func makeTwoToneMovie() async throws -> URL {
        try await makeMovie(frameCount: 30) { frame in
            frame < 15 ? 0 : 255
        }
    }

    private static func makePixelBuffer(fill: UInt8) throws -> CVPixelBuffer {
        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            320,
            240,
            kCVPixelFormatType_32BGRA,
            nil,
            &pixelBuffer
        )
        guard status == kCVReturnSuccess, let pixelBuffer else { throw MediaTestError() }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        if let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) {
            memset(baseAddress, Int32(fill), CVPixelBufferGetDataSize(pixelBuffer))
        }
        return pixelBuffer
    }

    static func makeSilentAudio() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("caf")
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1) else {
            throw MediaTestError()
        }
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44_100) else {
            throw MediaTestError()
        }
        buffer.frameLength = 44_100
        try file.write(from: buffer)
        return url
    }

    static func makeToneAudio() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("caf")
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1) else {
            throw MediaTestError()
        }
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let frameCount: AVAudioFrameCount = 44_100
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            throw MediaTestError()
        }
        buffer.frameLength = frameCount
        if let channel = buffer.floatChannelData?[0] {
            for frame in 0..<Int(frameCount) {
                channel[frame] = 0.5 * sin(2 * Float.pi * 440 * Float(frame) / 44_100)
            }
        }
        try file.write(from: buffer)
        return url
    }
}

@Suite("Audio-only composition")
@MainActor
struct AudioOnlyCompositionTests {
    @Test func compositionHandlesAudioOnlyMedia() async throws {
        let audioURL = try TestMovieFactory.makeSilentAudio()
        defer { try? FileManager.default.removeItem(at: audioURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 0.5))]
        )
        let built = try await AVCompositionBuilder(
            mediaLibrary: PipelineMediaLibrary(mediaURL: audioURL)
        ).makeComposition(for: timeline)
        #expect(built.composition.duration.seconds > 0.4)
    }

    @Test func compositionPlacesAudioTrackClipsAtTheirTimelineStart() async throws {
        let audioURL = try TestMovieFactory.makeToneAudio()
        defer { try? FileManager.default.removeItem(at: audioURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 0.5))],
            audioTracks: [
                [
                    TimelineAudioClip(
                        assetID: UUID(),
                        sourceRange: TimeRange(start: 0, duration: 0.5),
                        timelineStart: 2
                    )
                ]
            ]
        )
        let built = try await AVCompositionBuilder(
            mediaLibrary: PipelineMediaLibrary(mediaURL: audioURL)
        ).makeComposition(for: timeline)
        #expect(built.composition.duration.seconds >= 2.4)

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: outputURL) }
        let writtenURL = try await AVTimelineExportService(
            mediaLibrary: PipelineMediaLibrary(mediaURL: audioURL)
        ).export(timeline: timeline, captions: [], captionStyles: CaptionStyleSettings(), range: nil, target: .quality, canvas: .defaultCanvas, to: outputURL)
        let exportedDuration = try await AVURLAsset(url: writtenURL).load(.duration)
        #expect(exportedDuration.seconds >= 2.4)
    }
}
