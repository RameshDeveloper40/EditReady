import XCTest

final class BacklogFeaturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAgentReadsProjectState() throws {
        let app = launchApp()
        let field = app.textFields["Message to the agent"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))

        assertReadReply(inspecting: "What's on the timeline?", tool: "inspectTimeline", app: app, field: field)
        assertReadReply(inspecting: "List media", tool: "inspectMedia", app: app, field: field)
        assertReadReply(inspecting: "Read the transcript", tool: "inspectTranscript", app: app, field: field)
    }

    @MainActor
    func testLinkFieldValidatesBeforeFetching() throws {
        let app = launchApp()
        let field = app.textFields["agent.linkField"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))

        let addLink = app.buttons["agent.ingestLink"]
        XCTAssertTrue(addLink.exists)
        XCTAssertFalse(addLink.isEnabled)

        field.click()
        field.typeText("notaurl")
        XCTAssertTrue(waitUntil { addLink.isEnabled })
        addLink.click()

        let error = app.staticTexts["agent.linkError"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertEqual(error.value as? String, "Paste a full http or https link.")
    }

    @MainActor
    func testMotionGraphicsExportMenuState() throws {
        let app = launchApp()
        XCTAssertTrue(app.menuButtons["toolbar.export"].waitForExistence(timeout: 10))

        app.menuButtons["toolbar.export"].click()
        let item = app.menuItems["Export Motion Graphics (ProRes 4444)…"]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        XCTAssertFalse(item.isEnabled)
        app.typeKey(.escape, modifierFlags: [])

        selectGraphicsInspector(in: app)
        let lowerThird = app.buttons["Lower Third"]
        XCTAssertTrue(lowerThird.waitForExistence(timeout: 5))
        lowerThird.click()

        app.menuButtons["toolbar.export"].click()
        let enabledItem = app.menuItems["Export Motion Graphics (ProRes 4444)…"]
        XCTAssertTrue(enabledItem.waitForExistence(timeout: 5))
        XCTAssertTrue(enabledItem.isEnabled)
        enabledItem.click()
        XCTAssertTrue(app.dialogs["save-panel"].waitForExistence(timeout: 10))
        app.typeKey(.escape, modifierFlags: [])
    }

    @MainActor
    func testMotionGraphicsExportWritesMovie() throws {
        let app = launchApp()
        selectGraphicsInspector(in: app)
        let lowerThird = app.buttons["Lower Third"]
        XCTAssertTrue(lowerThird.waitForExistence(timeout: 10))
        lowerThird.click()

        app.menuButtons["toolbar.export"].click()
        let item = app.menuItems["Export Motion Graphics (ProRes 4444)…"]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.click()
        let exportedURL = try saveFile(named: "MotionGraphics.mov", in: app)
        defer { try? FileManager.default.removeItem(at: exportedURL) }

        let revealButton = app.buttons["export.reveal"]
        XCTAssertTrue(revealButton.waitForExistence(timeout: 60))
        XCTAssertTrue(FileManager.default.fileExists(atPath: exportedURL.path))
    }

    @MainActor
    func testCleanSpeechRequiresTranscript() throws {
        let app = launchApp()
        app.buttons["toolbar.transcript"].click()

        let cleanSpeech = app.buttons["transcript.cleanSpeech"]
        XCTAssertTrue(cleanSpeech.waitForExistence(timeout: 10))
        XCTAssertFalse(cleanSpeech.isEnabled)
    }

    @MainActor
    func testGenerationAutoAllowTogglesAreRevocable() throws {
        let app = launchApp()
        app.buttons["media.generate"].click()
        XCTAssertTrue(app.buttons["generation.settings"].waitForExistence(timeout: 10))
        app.buttons["generation.settings"].click()

        for capability in ["video", "image", "music", "speech"] {
            XCTAssertTrue(
                app.checkBoxes["generation.autoAllow.\(capability)"].waitForExistence(timeout: 5),
                "Missing auto-allow toggle for \(capability)"
            )
        }

        let speech = app.checkBoxes["generation.autoAllow.speech"]
        let original = toggleValue(speech)
        speech.click()
        XCTAssertTrue(waitUntil { toggleValue(speech) != original })

        app.buttons["generation.cancelSettings"].click()
        app.buttons["generation.settings"].click()
        let reopened = app.checkBoxes["generation.autoAllow.speech"]
        XCTAssertTrue(reopened.waitForExistence(timeout: 5))
        XCTAssertNotEqual(toggleValue(reopened), original)

        reopened.click()
        XCTAssertTrue(waitUntil { toggleValue(reopened) == original })

        app.buttons["generation.cancelSettings"].click()
        app.buttons["generation.done"].click()
    }

    private func assertReadReply(
        inspecting prompt: String,
        tool: String,
        app: XCUIApplication,
        field: XCUIElement
    ) {
        field.click()
        field.typeKey("a", modifierFlags: [.command])
        field.typeText(prompt)
        app.buttons["agent.send"].click()

        if app.buttons["Apply"].waitForExistence(timeout: 2) {
            app.buttons["Apply"].click()
        }

        let reply = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "\(tool):")
        ).firstMatch
        XCTAssertTrue(reply.waitForExistence(timeout: 10), "No reply for \(tool)")
    }

    private func toggleValue(_ element: XCUIElement) -> String {
        String(describing: element.value ?? "")
    }

    private func selectGraphicsInspector(in app: XCUIApplication) {
        let radioGroup = app.radioGroups["inspector.modePicker"]
        if radioGroup.exists {
            radioGroup.radioButtons["Graphics"].click()
        } else {
            app.buttons["Graphics"].firstMatch.click()
        }
    }
}
