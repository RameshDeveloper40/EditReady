import Foundation
import Testing
@testable import EditReady

@Suite("Color match")
struct ComputeColorMatchUseCaseTests {
    private let useCase = ComputeColorMatchUseCase()

    @Test func identicalStatisticsStayNeutral() {
        let statistics = ColorStatistics(meanRed: 0.5, meanGreen: 0.4, meanBlue: 0.3)

        let correction = useCase.execute(reference: statistics, target: statistics)

        #expect(correction == .neutral)
    }

    @Test func brighterReferenceRaisesExposure() {
        let reference = ColorStatistics(meanRed: 0.8, meanGreen: 0.8, meanBlue: 0.8)
        let target = ColorStatistics(meanRed: 0.2, meanGreen: 0.2, meanBlue: 0.2)

        let correction = useCase.execute(reference: reference, target: target)

        #expect(correction.exposure == ColorCorrection.exposureRange.upperBound)
    }

    @Test func warmerReferenceRaisesTemperature() {
        let reference = ColorStatistics(meanRed: 0.7, meanGreen: 0.5, meanBlue: 0.3)
        let target = ColorStatistics(meanRed: 0.3, meanGreen: 0.5, meanBlue: 0.7)

        let correction = useCase.execute(reference: reference, target: target)

        #expect(correction.temperature > 0)
    }

    @Test func flatterReferenceLowersSaturation() {
        let reference = ColorStatistics(meanRed: 0.5, meanGreen: 0.5, meanBlue: 0.5)
        let target = ColorStatistics(meanRed: 0.9, meanGreen: 0.1, meanBlue: 0.1)

        let correction = useCase.execute(reference: reference, target: target)

        #expect(correction.saturation < 1)
    }
}
