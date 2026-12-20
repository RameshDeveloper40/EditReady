import XCTest

final class TimelineEditingUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAddEditAndDeleteTitle() throws {
        let app = launchApp()
        app.menuButtons["timeline.addTitle"].click()
        app.menuItems["Lower Third"].click()
        let titleClip = app.descendants(matching: .any).matching(identifier: "timeline.title").firstMatch
        XCTAssertTrue(titleClip.waitForExistence(timeout: 10))

        app.radioButtons["Graphics"].click()
        let headline = app.textFields["title.headline"]
        XCTAssertTrue(headline.waitForExistence(timeout: 10))
        headline.click()
        headline.typeKey("a", modifierFlags: [.command])
        headline.typeText("Edited Headline")
        app.buttons["title.apply"].click()

        app.buttons["timeline.delete"].click()

        XCTAssertTrue(waitUntil { !titleClip.exists })
    }

    @MainActor
    func testMediaSearchFiltersRows() throws {
        let fixtureURL = try TestMovieFixture.makeMovie()
        defer { try? FileManager.default.removeItem(at: fixtureURL) }
        let app = launchApp()
        app.buttons["toolbar.import"].click()
        selectFile(at: fixtureURL, in: app)
        XCTAssertTrue(app.staticTexts["ui-test-movie"].waitForExistence(timeout: 15))

        let search = app.textFields["Search media"]
        search.click()
        search.typeText("zzz")

        XCTAssertEqual(search.value as? String, "zzz")
        XCTAssertTrue(waitUntil(timeout: 10) { !app.staticTexts["ui-test-movie"].exists })
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", "No matches")).firstMatch.exists
        )

        app.buttons["Clear"].click()

        XCTAssertTrue(app.staticTexts["ui-test-movie"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testExportTargetLabelShowsMaximum() throws {
        let app = launchApp()
        app.menuButtons["toolbar.export"].click()
        app.menuButtons["toolbar.export"].menuItems["25 MB"].click()

        let label = app.staticTexts["transport.exportTarget"]
        XCTAssertTrue(label.waitForExistence(timeout: 5))
        XCTAssertEqual(label.value as? String, "Max 25 MB")
    }

    @MainActor
    func testFCPXMLImportAsksForConfirmation() throws {
        let xmlURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("fcpxml")
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9"></fcpxml>
        """.write(to: xmlURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: xmlURL) }
        let app = launchApp()

        app.buttons["toolbar.import"].click()
        selectFile(at: xmlURL, in: app)

        let confirmation = app.staticTexts["Replace the current timeline?"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 10))
        app.buttons["Cancel"].firstMatch.click()
        XCTAssertTrue(waitUntil { !confirmation.exists })

        app.buttons["toolbar.import"].click()
        selectFile(at: xmlURL, in: app)
        XCTAssertTrue(confirmation.waitForExistence(timeout: 10))
        app.buttons["Import"].firstMatch.click()
        XCTAssertTrue(waitUntil { !confirmation.exists })
    }

    @MainActor
    func testVersionsDeleteRemovesCheckpoint() throws {
        let app = launchApp()
        app.buttons["toolbar.versions"].click()
        let nameField = app.textFields["versions.nameField"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 10))
        nameField.click()
        nameField.typeText("Deletable")
        app.buttons["versions.save"].click()
        let deleteButtons = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'versions.delete.'")
        )
        XCTAssertTrue(deleteButtons.firstMatch.waitForExistence(timeout: 5))
        let initialCount = deleteButtons.count

        deleteButtons.firstMatch.click()

        XCTAssertTrue(waitUntil { deleteButtons.count == initialCount - 1 })
        app.buttons["versions.done"].click()
    }

    @MainActor
    func testShortcutPresetChangesBindings() throws {
        let app = launchApp()
        app.buttons["toolbar.shortcuts"].click()
        let deleteBinding = app.buttons["shortcuts.binding.deleteSelection"]
        XCTAssertTrue(deleteBinding.waitForExistence(timeout: 10))

        app.radioButtons["Final Cut Pro"].click()

        XCTAssertTrue(waitUntil { deleteBinding.label == "⌫" })
        app.radioButtons["EditReady"].click()
        app.buttons["shortcuts.done"].click()
    }
}
