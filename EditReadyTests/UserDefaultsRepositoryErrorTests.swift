import Foundation
import Testing
@testable import EditReady

@Suite("UserDefaults repository errors")
@MainActor
struct UserDefaultsRepositoryErrorTests {
    @Test func shortcutErrorDescribesTheReason() {
        #expect(
            ShortcutSettingsError.unreadable(reason: "bad data").errorDescription
                == "Saved keyboard shortcuts could not be read: bad data"
        )
    }

    @Test func exportHistoryErrorDescribesTheReason() {
        #expect(
            ExportHistoryError.unreadable(reason: "bad data").errorDescription
                == "Saved export history could not be read: bad data"
        )
    }

    @Test func corruptShortcutDataReportsItsReason() async {
        let defaults = UserDefaults(suiteName: "shortcut-error-tests-\(UUID().uuidString)")!
        defaults.set(Data("not json".utf8), forKey: "editor.shortcutSettings")
        let repository = UserDefaultsShortcutSettingsRepository(userDefaults: defaults)

        do {
            _ = try await repository.load()
            Issue.record("Expected the corrupt shortcut data to throw.")
        } catch {
            #expect(error is ShortcutSettingsError)
            #expect(error.localizedDescription.hasPrefix("Saved keyboard shortcuts could not be read:"))
        }
    }

    @Test func corruptExportHistoryReportsItsReason() async {
        let defaults = UserDefaults(suiteName: "export-error-tests-\(UUID().uuidString)")!
        defaults.set(Data("not json".utf8), forKey: "editor.exportHistory")
        let repository = UserDefaultsExportHistoryRepository(defaults: defaults)

        do {
            _ = try await repository.loadJobs()
            Issue.record("Expected the corrupt export history to throw.")
        } catch {
            #expect(error is ExportHistoryError)
            #expect(error.localizedDescription.hasPrefix("Saved export history could not be read:"))
        }
    }

    @Test func savingAnEmptyExportHistoryClearsStoredJobs() async throws {
        let defaults = UserDefaults(suiteName: "export-empty-tests-\(UUID().uuidString)")!
        let repository = UserDefaultsExportHistoryRepository(defaults: defaults)
        let job = ExportJob(
            destinationURL: URL(fileURLWithPath: "/tmp/Edit.mp4"),
            includeCaptions: false,
            targetMegabytes: 0,
            range: nil,
            canvas: .defaultCanvas,
            captionStyles: CaptionStyleSettings()
        )
        try await repository.saveJobs([job])

        try await repository.saveJobs([])

        #expect(try await repository.loadJobs().isEmpty)
    }
}
