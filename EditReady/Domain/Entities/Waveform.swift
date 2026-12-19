import Foundation

nonisolated enum WaveformPeaks {
    static func peaks(from samples: [Float], bucketCount: Int) -> [Float] {
        guard bucketCount > 0, !samples.isEmpty else { return [] }
        let effectiveBucketCount = min(bucketCount, samples.count)
        var peaks = [Float](repeating: 0, count: effectiveBucketCount)
        for (index, sample) in samples.enumerated() {
            let bucketIndex = min(effectiveBucketCount - 1, index * effectiveBucketCount / samples.count)
            peaks[bucketIndex] = max(peaks[bucketIndex], min(1, abs(sample)))
        }
        return peaks
    }
}
