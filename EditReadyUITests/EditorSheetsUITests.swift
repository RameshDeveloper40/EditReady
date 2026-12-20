import XCTest

final class EditorSheetsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGenerationSheetOpensAndCloses() throws {
        let app = launchApp()

        app.buttons["media.generate"].click()

        XCTAssertTrue(app.buttons["generation.done"].waitForExistence(timeout: 10))
        app.buttons["generation.done"].click()
        XCTAssertTrue(waitUntil { !app.buttons["generation.done"].exists })
    }

    @MainActor
    func testGenerationSettingsCancelRevertsEdits() throws {
        let app = launchApp()
        app.buttons["media.generate"].click()
        XCTAssertTrue(app.buttons["generation.settings"].waitForExistence(timeout: 10))
        app.buttons["generation.settings"].click()
        let field = app.textFields["generation.endpoint"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let original = field.value as? String ?? ""
        field.click()
        field.typeKey("a", modifierFlags: [.command])
        field.typeText("http://changed.example.com")

        app.buttons["generation.cancelSettings"].click()
        app.buttons["generation.settings"].click()

        XCTAssertTrue(waitUntil { (field.value as? String) == original })
        app.buttons["generation.done"].click()
    }

    @MainActor
    func testAgentModelSettingsCancelRevertsEdits() throws {
        let app = launchApp()
        agentSettingsMenu(in: app).click()
        app.menuItems["Model Settings…"].click()
        let field = app.textFields["agent.endpoint"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        let original = field.value as? String ?? ""
        field.click()
        field.typeKey("a", modifierFlags: [.command])
        field.typeText("http://changed.example.com")

        app.buttons["agent.cancelModelSettings"].click()
        agentSettingsMenu(in: app).click()
        app.menuItems["Model Settings…"].click()

        XCTAssertTrue(waitUntil { (field.value as? String) == original })
        app.buttons["agent.cancelModelSettings"].click()
    }

    private func agentSettingsMenu(in app: XCUIApplication) -> XCUIElement {
        let menuButton = app.menuButtons["agent.settingsMenu"]
        if menuButton.exists { return menuButton }
        return app.descendants(matching: .any)["agent.settingsMenu"]
    }

    @MainActor
    func testVersionsSheetSavesCheckpoint() throws {
        let app = launchApp()
        app.buttons["toolbar.versions"].click()
        let nameField = app.textFields["versions.nameField"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 10))
        let name = "UI Checkpoint \(Int.random(in: 1000...9999))"
        nameField.click()
        nameField.typeText(name)

        app.buttons["versions.save"].click()

        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5))
        app.buttons["versions.done"].click()
    }

    @MainActor
    func testCaptionStylesSheetOpensAndCloses() throws {
        let app = launchApp()
        app.buttons["toolbar.captionStyles"].click()
        XCTAssertTrue(app.buttons["captionStyles.done"].waitForExistence(timeout: 10))

        app.buttons["captionStyles.preset.outline"].click()
        app.buttons["captionStyles.done"].click()

        XCTAssertTrue(waitUntil { !app.buttons["captionStyles.done"].exists })
    }

    @MainActor
    func testExportQueueSheetOpensAndCloses() throws {
        let app = launchApp()
        app.menuButtons["toolbar.export"].click()
        app.menuItems["Export Queue…"].click()

        XCTAssertTrue(app.buttons["exportQueue.done"].waitForExistence(timeout: 10))
        app.buttons["exportQueue.done"].click()
        XCTAssertTrue(waitUntil { !app.buttons["exportQueue.done"].exists })
    }

    @MainActor
    func testShortcutRecorderAppliesBinding() throws {
        let app = launchApp()
        app.buttons["toolbar.shortcuts"].click()
        let binding = app.buttons["shortcuts.binding.split"]
        XCTAssertTrue(binding.waitForExistence(timeout: 10))

        binding.click()
        app.typeKey("j", modifierFlags: [.command, .option])

        XCTAssertTrue(waitUntil { binding.label.contains("⌥⌘J") })
        app.buttons["shortcuts.done"].click()
    }

    @MainActor
    func testShortcutRecorderRejectsConflict() throws {
        let app = launchApp()
        app.buttons["toolbar.shortcuts"].click()
        let binding = app.buttons["shortcuts.binding.split"]
        XCTAssertTrue(binding.waitForExistence(timeout: 10))

        binding.click()
        app.typeKey("z", modifierFlags: [.command])

        XCTAssertTrue(app.staticTexts["shortcuts.validation"].waitForExistence(timeout: 5))
        app.buttons["shortcuts.done"].click()
    }
}
