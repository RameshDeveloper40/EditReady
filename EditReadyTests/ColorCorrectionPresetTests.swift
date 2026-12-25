import Foundation
import Testing
@testable import EditReady

@Suite("Color correction presets")
struct ColorCorrectionPresetTests {
    @Test func cinematicPromptFromChatAppliesCinematicPreset() throws {
        let plan = try InterpretAgentCommandUseCase().execute(
            prompt: "do the cinematic color correction for video"
        )
        #expect(plan.commands == [.applyColorCorrectionPreset(preset: .cinematic)])
    }

    @Test func genericColorCorrectionAppliesBalancedPreset() throws {
        let plan = try InterpretAgentCommandUseCase().execute(
            prompt: "do color correction to video"
        )
        #expect(plan.commands == [.applyColorCorrectionPreset(preset: .balanced)])
    }

    @Test func warmColorPromptAppliesWarmPreset() throws {
        let plan = try InterpretAgentCommandUseCase().execute(
            prompt: "make the colors warm"
        )
        #expect(plan.commands == [.applyColorCorrectionPreset(preset: .warm)])
    }

    @Test func unknownPromptStillReportsUnsupported() {
        #expect(throws: UnsupportedAgentRequest.self) {
            _ = try InterpretAgentCommandUseCase().execute(prompt: "add options")
        }
    }

    @Test func cinematicPresetHasConcreteCorrections() {
        #expect(
            ColorCorrectionPreset.cinematic.correction
                == ColorCorrection(exposure: -0.15, contrast: 1.30, saturation: 0.82, temperature: -18)
        )
    }

    @Test func everyPresetCorrectionStaysInRange() {
        for preset in ColorCorrectionPreset.allCases {
            let correction = preset.correction
            #expect(ColorCorrection.exposureRange.contains(correction.exposure), "\(preset.rawValue) exposure")
            #expect(ColorCorrection.contrastRange.contains(correction.contrast), "\(preset.rawValue) contrast")
            #expect(ColorCorrection.saturationRange.contains(correction.saturation), "\(preset.rawValue) saturation")
            #expect(ColorCorrection.temperatureRange.contains(correction.temperature), "\(preset.rawValue) temperature")
            #expect(!correction.isNeutral, "\(preset.rawValue) differs from neutral")
        }
    }

    @Test func modelPlanParsesPresetName() throws {
        let plan = try ParseModelAgentPlanUseCase().execute(
            #"{"commands":[{"type":"applyColorCorrectionPreset","preset":"cinematic"}]}"#
        )
        #expect(plan.commands == [.applyColorCorrectionPreset(preset: .cinematic)])
    }

    @Test func modelPlanRejectsUnknownPreset() {
        #expect(throws: InvalidAgentPlanError.unknownColorPreset("blockbuster")) {
            _ = try ParseModelAgentPlanUseCase().execute(
                #"{"commands":[{"type":"applyColorCorrectionPreset","preset":"blockbuster"}]}"#
            )
        }
    }
}
