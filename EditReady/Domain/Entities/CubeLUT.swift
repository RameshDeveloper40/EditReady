import Foundation

nonisolated enum CubeLUTParseError: LocalizedError, Equatable {
    case missingSize
    case invalidSize(Int)
    case unsupported1DSize
    case wrongEntryCount(expected: Int, actual: Int)
    case invalidValue(String)

    var errorDescription: String? {
        switch self {
        case .missingSize:
            return "The LUT file has no LUT_3D_SIZE line."
        case .invalidSize(let size):
            return "The LUT size \(size) is not supported. Use a size from 2 to 64."
        case .unsupported1DSize:
            return "One-dimensional LUTs are not supported. Export a 3D LUT instead."
        case .wrongEntryCount(let expected, let actual):
            return "The LUT has \(actual) entries. A 3D LUT of this size needs \(expected)."
        case .invalidValue(let line):
            return "The LUT line is not three numbers: \(line)"
        }
    }
}

/// A parsed `.cube` 3D LUT. `values` are RGB triples in `.cube` file order:
/// red varies slowest, blue fastest. Entry (r, g, b) sits at
/// `((r * size) + g) * size + b`.
nonisolated struct CubeLUT: Equatable, Codable, Sendable {
    static let minimumSize = 2
    static let maximumSize = 64

    var title: String?
    let size: Int
    var values: [Double]
    var domainMinimum: [Double]
    var domainMaximum: [Double]

    init(
        title: String? = nil,
        size: Int,
        values: [Double],
        domainMinimum: [Double] = [0, 0, 0],
        domainMaximum: [Double] = [1, 1, 1]
    ) {
        self.title = title
        self.size = size
        self.values = values
        self.domainMinimum = domainMinimum
        self.domainMaximum = domainMaximum
    }

    static func parse(_ text: String) throws -> CubeLUT {
        var title: String?
        var size: Int?
        var domainMinimum: [Double] = [0, 0, 0]
        var domainMaximum: [Double] = [1, 1, 1]
        var values: [Double] = []

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let uppercasedLine = line.uppercased()
            if uppercasedLine.hasPrefix("TITLE") {
                title = line
                    .dropFirst("TITLE".count)
                    .trimmingCharacters(in: .whitespaces)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
                continue
            }
            if uppercasedLine.hasPrefix("LUT_1D_SIZE") {
                throw CubeLUTParseError.unsupported1DSize
            }
            if uppercasedLine.hasPrefix("LUT_3D_SIZE") {
                let parts = line.split(separator: " ")
                guard parts.count == 2, let parsedSize = Int(parts[1]) else {
                    throw CubeLUTParseError.missingSize
                }
                guard (minimumSize...maximumSize).contains(parsedSize) else {
                    throw CubeLUTParseError.invalidSize(parsedSize)
                }
                size = parsedSize
                continue
            }
            if uppercasedLine.hasPrefix("DOMAIN_MIN") {
                domainMinimum = try parseTriple(line, keywordLength: "DOMAIN_MIN".count)
                continue
            }
            if uppercasedLine.hasPrefix("DOMAIN_MAX") {
                domainMaximum = try parseTriple(line, keywordLength: "DOMAIN_MAX".count)
                continue
            }
            values.append(contentsOf: try parseTriple(line, keywordLength: 0))
        }

        guard let size else { throw CubeLUTParseError.missingSize }
        let expectedCount = size * size * size * 3
        guard values.count == expectedCount else {
            throw CubeLUTParseError.wrongEntryCount(expected: size * size * size, actual: values.count / 3)
        }
        return CubeLUT(
            title: title,
            size: size,
            values: values,
            domainMinimum: domainMinimum,
            domainMaximum: domainMaximum
        )
    }

    private static func parseTriple(_ line: String, keywordLength: Int) throws -> [Double] {
        let remainder = String(line.dropFirst(keywordLength))
        let parts = remainder.split(whereSeparator: { $0 == " " || $0 == "\t" })
        guard parts.count == 3, let first = Double(parts[0]), let second = Double(parts[1]),
              let third = Double(parts[2]) else {
            throw CubeLUTParseError.invalidValue(line)
        }
        return [first, second, third]
    }

    func sample(red: Double, green: Double, blue: Double) -> (red: Double, green: Double, blue: Double) {
        let inputs = [red, green, blue]
        var scaled: [Double] = []
        for channel in 0..<3 {
            let minimum = domainMinimum[channel]
            let range = max(domainMaximum[channel] - minimum, 0.000_001)
            let normalized = min(max((inputs[channel] - minimum) / range, 0), 1)
            scaled.append(normalized * Double(size - 1))
        }
        let lower = scaled.map { Int($0.rounded(.down)) }
        let fractions = zip(scaled, lower).map { $0 - Double($1) }

        var result = (red: 0.0, green: 0.0, blue: 0.0)
        for redOffset in [0, 1] {
            for greenOffset in [0, 1] {
                for blueOffset in [0, 1] {
                    let weight = weight(
                        redOffset: redOffset, greenOffset: greenOffset, blueOffset: blueOffset,
                        fractions: fractions
                    )
                    guard weight > 0 else { continue }
                    let entry = entry(
                        red: min(lower[0] + redOffset, size - 1),
                        green: min(lower[1] + greenOffset, size - 1),
                        blue: min(lower[2] + blueOffset, size - 1)
                    )
                    result.red += weight * entry.red
                    result.green += weight * entry.green
                    result.blue += weight * entry.blue
                }
            }
        }
        return result
    }

    /// Float RGBA data in CIColorCube order. Red changes fastest, then
    /// green, then blue.
    func colorCubeFloats() -> [Float] {
        var floats: [Float] = []
        floats.reserveCapacity(size * size * size * 4)
        for blueIndex in 0..<size {
            for greenIndex in 0..<size {
                for redIndex in 0..<size {
                    let entry = entry(red: redIndex, green: greenIndex, blue: blueIndex)
                    floats.append(Float(entry.red))
                    floats.append(Float(entry.green))
                    floats.append(Float(entry.blue))
                    floats.append(1)
                }
            }
        }
        return floats
    }

    private func weight(
        redOffset: Int,
        greenOffset: Int,
        blueOffset: Int,
        fractions: [Double]
    ) -> Double {
        let redWeight = redOffset == 0 ? 1 - fractions[0] : fractions[0]
        let greenWeight = greenOffset == 0 ? 1 - fractions[1] : fractions[1]
        let blueWeight = blueOffset == 0 ? 1 - fractions[2] : fractions[2]
        return redWeight * greenWeight * blueWeight
    }

    private func entry(red: Int, green: Int, blue: Int) -> (red: Double, green: Double, blue: Double) {
        let base = (((red * size) + green) * size + blue) * 3
        guard base + 2 < values.count else { return (red: 0, green: 0, blue: 0) }
        return (red: values[base], green: values[base + 1], blue: values[base + 2])
    }
}
