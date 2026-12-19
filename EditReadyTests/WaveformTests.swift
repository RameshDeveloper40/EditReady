import Foundation
import Testing
@testable import EditReady

@Suite("Waveform peaks")
struct WaveformPeaksTests {
    @Test func emptySamplesProduceNoPeaks() {
        #expect(WaveformPeaks.peaks(from: [], bucketCount: 10).isEmpty)
    }

    @Test func zeroBucketsProduceNoPeaks() {
        #expect(WaveformPeaks.peaks(from: [0.5, 0.2], bucketCount: 0).isEmpty)
    }

    @Test func oneBucketKeepsLoudestSample() {
        #expect(WaveformPeaks.peaks(from: [0.1, -0.8, 0.3], bucketCount: 1) == [0.8])
    }

    @Test func bucketsUsePeakAmplitude() {
        #expect(WaveformPeaks.peaks(from: [0.1, -0.2, 0.3, 0.4], bucketCount: 2) == [0.2, 0.4])
    }

    @Test func moreBucketsThanSamplesKeepsOnePerSample() {
        #expect(WaveformPeaks.peaks(from: [0.5, 0.7], bucketCount: 10) == [0.5, 0.7])
    }

    @Test func amplitudesClampToOne() {
        #expect(WaveformPeaks.peaks(from: [2, -3], bucketCount: 2) == [1, 1])
    }
}
