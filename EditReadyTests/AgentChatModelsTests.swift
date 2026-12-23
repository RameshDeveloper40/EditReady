import Foundation
import Testing
@testable import EditReady

@Suite("Agent chat models")
struct AgentChatModelsTests {
    @Test func settingsDefaultsAutoApplyAndAllowEveryCategory() {
        let settings = AgentSettings()

        #expect(settings.autoApplyEdits)
        #expect(!settings.detailedReplies)
        #expect(settings.autoAllowCategories == Set(AgentActionCategory.allCases))
    }

    @Test func commandReportKnowsWhenSomethingWasPerformed() {
        #expect(!AgentCommandReport().didPerformAnything)

        var report = AgentCommandReport()
        report.performedCommands = [.undo]
        #expect(report.didPerformAnything)
    }
}
