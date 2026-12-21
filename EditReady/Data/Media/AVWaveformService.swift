import AVFoundation
import Foundation

enum WaveformError: LocalizedError {
    case readFailed

    var errorDescription: String? {
        switch self {
        case .readFailed:
            return "The audio waveform could not be read."
        }
    }
}

struct AVWaveformService: WaveformService {
    private let mediaLibrary: any MediaLibraryRepository

    init(mediaLibrary: any MediaLibraryRepository) {
        self.mediaLibrary = mediaLibrary
    }

    func peaks(for assetID: UUID, bucketCount: Int) async throws -> [Float] {
        let mediaURL = try await mediaLibrary.url(for: assetID)
        let didAccess = mediaURL.startAccessingSecurityScopedResource()
        defer { if didAccess { mediaURL.stopAccessingSecurityScopedResource() } }
        return try await Self.readPeaks(from: mediaURL, bucketCount: bucketCount)
    }

    @concurrent
    nonisolated private static func readPeaks(from mediaURL: URL, bucketCount: Int) async throws -> [Float] {
        guard bucketCount > 0 else { return [] }
        let asset = AVURLAsset(url: mediaURL)
        guard let audioTrack = try await asset.loadTracks(withMediaType: .audio).first else { return [] }
        let duration = try await asset.load(.duration)
        guard duration.isNumeric, duration.seconds > 0 else { return [] }

        let (sampleRate, channelCount) = try await audioFormat(of: audioTrack)
        let totalSamples = max(1, Int(duration.seconds * sampleRate * Double(channelCount)))
        let samplesPerBucket = max(1, totalSamples / bucketCount)

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(
            track: audioTrack,
            outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false
            ]
        )
        guard reader.canAdd(output) else { throw WaveformError.readFailed }
        let provider = reader.outputProvider(for: output)
        try reader.start()

        var peaks = [Float](repeating: 0, count: bucketCount)
        var processedSamples = 0
        while let readyBuffer = try await provider.next() {
            if Task.isCancelled {
                reader.cancelReading()
                return []
            }
            readyBuffer.withUnsafeSampleBuffer { sampleBuffer in
                guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { return }
                let sampleCount = CMBlockBufferGetDataLength(blockBuffer) / MemoryLayout<Int16>.size
                guard sampleCount > 0 else { return }
                var dataPointer: UnsafeMutablePointer<Int8>?
                let pointerStatus = CMBlockBufferGetDataPointer(
                    blockBuffer,
                    atOffset: 0,
                    lengthAtOffsetOut: nil,
                    totalLengthOut: nil,
                    dataPointerOut: &dataPointer
                )
                guard pointerStatus == kCMBlockBufferNoErr, let dataPointer else { return }
                dataPointer.withMemoryRebound(to: Int16.self, capacity: sampleCount) { samples in
                    for index in 0..<sampleCount {
                        let bucketIndex = min(bucketCount - 1, processedSamples / samplesPerBucket)
                        let amplitude = abs(Float(samples[index]) / Float(Int16.max))
                        if amplitude > peaks[bucketIndex] {
                            peaks[bucketIndex] = amplitude
                        }
                        processedSamples += 1
                    }
                }
            }
        }
        guard reader.status != .failed else { throw reader.error ?? WaveformError.readFailed }
        return peaks
    }

    nonisolated private static func audioFormat(
        of audioTrack: AVAssetTrack
    ) async throws -> (sampleRate: Double, channelCount: Int) {
        let formatDescriptions = try await audioTrack.load(.formatDescriptions)
        guard let formatDescription = formatDescriptions.first,
              let streamDescription = CMAudioFormatDescriptionGetStreamBasicDescription(formatDescription)
        else {
            return (44_100, 1)
        }
        let sampleRate = streamDescription.pointee.mSampleRate > 0
            ? streamDescription.pointee.mSampleRate
            : 44_100
        let channelCount = max(1, Int(streamDescription.pointee.mChannelsPerFrame))
        return (sampleRate, channelCount)
    }
}
