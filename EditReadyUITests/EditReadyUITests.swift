import XCTest

final class EditReadyUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testInspectorModesAndZoomControls() throws {
        let app = launchApp()

        XCTAssertTrue(app.staticTexts["MEDIA"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["AGENT"].exists)
        XCTAssertTrue(app.staticTexts["TIMELINE"].exists)

        app.buttons["toolbar.transcript"].click()
        XCTAssertTrue(app.staticTexts["TRANSCRIPT"].waitForExistence(timeout: 5))

        app.buttons["toolbar.transcript"].click()
        XCTAssertTrue(app.staticTexts["AGENT"].waitForExistence(timeout: 5))

        clickInspectorMode("Graphics", in: app)
        XCTAssertTrue(app.staticTexts["TITLES"].waitForExistence(timeout: 5))
        clickInspectorMode("Color", in: app)
        XCTAssertTrue(app.staticTexts["COLOR"].waitForExistence(timeout: 5))
        clickInspectorMode("Chat", in: app)
        XCTAssertTrue(app.staticTexts["AGENT"].waitForExistence(timeout: 5))

        let zoomLabel = app.staticTexts["timeline.zoomLabel"]
        app.buttons["timeline.zoomIn"].click()
        XCTAssertTrue(waitUntil { (zoomLabel.value as? String) == "125%" })
        app.buttons["timeline.zoomOut"].click()
        XCTAssertTrue(waitUntil { (zoomLabel.value as? String) == "100%" })

        XCTAssertTrue(app.buttons["transport.play"].exists)
        XCTAssertTrue(app.buttons["transport.captions"].exists)
    }

    private func clickInspectorMode(_ title: String, in app: XCUIApplication) {
        let radioGroup = app.radioGroups["inspector.modePicker"]
        if radioGroup.exists {
            radioGroup.radioButtons[title].click()
        } else {
            app.buttons[title].firstMatch.click()
        }
    }

    @MainActor
    func testProjectRenameUpdatesField() throws {
        let app = launchApp()
        let nameField = app.textFields["project.nameField"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 10))
        nameField.click()
        nameField.typeKey("a", modifierFlags: [.command])
        nameField.typeText("UI Test Project")
        nameField.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(waitUntil { (nameField.value as? String) == "UI Test Project" })
    }

    @MainActor
    func testExportDisabledOnEmptyTimeline() throws {
        let app = launchApp()
        XCTAssertTrue(app.menuButtons["toolbar.export"].waitForExistence(timeout: 10))
        app.menuButtons["toolbar.export"].click()
        let exportVideoItem = app.menuButtons["toolbar.export"].menuItems["Export Video…"]
        XCTAssertTrue(exportVideoItem.waitForExistence(timeout: 5))
        XCTAssertFalse(exportVideoItem.isEnabled)
        app.typeKey(.escape, modifierFlags: [])
    }

    @MainActor
    func testAddAndRemoveAudioTrack() throws {
        let app = launchApp()
        XCTAssertTrue(app.buttons["timeline.addAudioTrack"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["A1"].exists)
        app.buttons["timeline.addAudioTrack"].click()
        XCTAssertTrue(app.staticTexts["A2"].waitForExistence(timeout: 5))
        app.buttons["timeline.removeAudioTrack.1"].click()
        XCTAssertTrue(waitUntil { !app.staticTexts["A2"].exists })
        XCTAssertTrue(app.staticTexts["A1"].exists)
    }

    @MainActor
    func testImportAddSplitAndExportFlow() throws {
        let fixtureURL = try TestMovieFixture.makeMovie()
        defer { try? FileManager.default.removeItem(at: fixtureURL) }

        let app = launchApp()
        XCTAssertTrue(app.buttons["toolbar.import"].waitForExistence(timeout: 10))
        app.buttons["toolbar.import"].click()
        selectFile(at: fixtureURL, in: app)

        let mediaRow = app.staticTexts["ui-test-movie"]
        XCTAssertTrue(mediaRow.waitForExistence(timeout: 15))

        app.buttons["media.add"].firstMatch.click()
        let timelineClips = app.descendants(matching: .any).matching(identifier: "timeline.videoClip")
        XCTAssertTrue(timelineClips.firstMatch.waitForExistence(timeout: 15))
        XCTAssertEqual(timelineClips.count, 1)

        let slider = app.sliders["transport.slider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        slider.adjust(toNormalizedSliderPosition: 0.5)
        app.buttons["timeline.split"].click()
        XCTAssertTrue(waitUntil { timelineClips.count == 2 })

        app.menuButtons["toolbar.export"].click()
        app.menuButtons["toolbar.export"].menuItems["Export Video…"].click()
        let exportedURL = try saveFile(named: "Edit.mp4", in: app)
        defer { try? FileManager.default.removeItem(at: exportedURL) }

        let revealButton = app.buttons["export.reveal"]
        XCTAssertTrue(revealButton.waitForExistence(timeout: 60))
        XCTAssertTrue(FileManager.default.fileExists(atPath: exportedURL.path))
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            let app = XCUIApplication()
            app.launchArguments = ["-uiTesting"]
            app.launch()
        }
    }
}
