import Foundation

nonisolated struct GenerateLibraryAudioUseCase {
    static let sampleRate = 22_050

    func execute(item: MediaLibraryCatalogItem) -> Data {
        let samples = samples(for: item)
        return wavData(samples: samples, sampleRate: Self.sampleRate)
    }

    private func samples(for item: MediaLibraryCatalogItem) -> [Int16] {
        switch item.id {
        case "calm-pad": return calmPadSamples(durationSeconds: item.durationSeconds)
        case "upbeat-pulse": return upbeatPulseSamples(durationSeconds: item.durationSeconds)
        case "soft-whoosh": return softWhooshSamples(durationSeconds: item.durationSeconds)
        case "ui-click": return uiClickSamples(durationSeconds: item.durationSeconds)
        default: return uiClickSamples(durationSeconds: item.durationSeconds)
        }
    }

    private func calmPadSamples(durationSeconds: Double) -> [Int16] {
        let frequencies = [261.63, 329.63, 392.00]
        return sampleBuffer(durationSeconds: durationSeconds) { time, _ in
            let attack = min(time / 1.0, 1)
            let releaseStart = durationSeconds - 2.0
            let release = time > releaseStart ? max(0, (durationSeconds - time) / 2.0) : 1
            let envelope = min(attack, release)
            let value = frequencies.reduce(0.0) { sum, frequency in
                sum + sin(2 * Double.pi * frequency * time)
            } / Double(frequencies.count)
            return value * envelope * 0.30
        }
    }

    private func upbeatPulseSamples(durationSeconds: Double) -> [Int16] {
        let beatSeconds = 0.5
        return sampleBuffer(durationSeconds: durationSeconds) { time, _ in
            let beatPosition = time.truncatingRemainder(dividingBy: beatSeconds)
            let blip = beatPosition < 0.09
                ? sin(2 * Double.pi * 880 * beatPosition) * exp(-beatPosition * 30)
                : 0
            let bass = sin(2 * Double.pi * 110 * time) * 0.35
            return (blip * 0.5 + bass) * 0.6
        }
    }

    private func softWhooshSamples(durationSeconds: Double) -> [Int16] {
        var state: UInt32 = 2_227_904_603
        var smoothed = 0.0
        return sampleBuffer(durationSeconds: durationSeconds) { time, _ in
            state = state &* 1_664_525 &+ 1_013_904_223
            let noise = Double(state >> 8) / Double(UInt32.max) * 2 - 1
            smoothed += 0.08 * (noise - smoothed)
            let envelope = sin(Double.pi * time / durationSeconds)
            return smoothed * envelope * 1.6
        }
    }

    private func uiClickSamples(durationSeconds: Double) -> [Int16] {
        sampleBuffer(durationSeconds: durationSeconds) { time, _ in
            sin(2 * Double.pi * 1400 * time) * exp(-time * 28) * 0.55
        }
    }

    private func sampleBuffer(
        durationSeconds: Double,
        _ value: (Double, Int) -> Double
    ) -> [Int16] {
        let count = max(0, Int(durationSeconds * Double(Self.sampleRate)))
        return (0..<count).map { index in
            let time = Double(index) / Double(Self.sampleRate)
            let clamped = min(max(value(time, index), -1), 1)
            return Int16(clamped * Double(Int16.max))
        }
    }

    private func wavData(samples: [Int16], sampleRate: Int) -> Data {
        var data = Data()
        let dataBytes = samples.count * 2
        data.append(contentsOf: [UInt8]("RIFF".utf8))
        appendLittleEndian(UInt32(36 + dataBytes), to: &data)
        data.append(contentsOf: [UInt8]("WAVE".utf8))
        data.append(contentsOf: [UInt8]("fmt ".utf8))
        appendLittleEndian(UInt32(16), to: &data)
        appendLittleEndian(UInt16(1), to: &data)
        appendLittleEndian(UInt16(1), to: &data)
        appendLittleEndian(UInt32(sampleRate), to: &data)
        appendLittleEndian(UInt32(sampleRate * 2), to: &data)
        appendLittleEndian(UInt16(2), to: &data)
        appendLittleEndian(UInt16(16), to: &data)
        data.append(contentsOf: [UInt8]("data".utf8))
        appendLittleEndian(UInt32(dataBytes), to: &data)
        for sample in samples {
            appendLittleEndian(UInt16(bitPattern: sample), to: &data)
        }
        return data
    }

    private func appendLittleEndian(_ value: UInt32, to data: inout Data) {
        data.append(UInt8(value & 0xFF))
        data.append(UInt8((value >> 8) & 0xFF))
        data.append(UInt8((value >> 16) & 0xFF))
        data.append(UInt8((value >> 24) & 0xFF))
    }

    private func appendLittleEndian(_ value: UInt16, to data: inout Data) {
        data.append(UInt8(value & 0xFF))
        data.append(UInt8((value >> 8) & 0xFF))
    }
}
