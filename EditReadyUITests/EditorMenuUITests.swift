import XCTest

final class EditorMenuUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testFileEditAndExportMenusExposeCommands() throws {
        let app = launchApp()
        let menuBar = app.menuBars

        menuBar.menuBarItems["File"].click()
        for title in ["New Project", "Open…", "Import Media…", "Save"] {
            XCTAssertTrue(app.menuItems[title].waitForExistence(timeout: 5), "\(title) missing from File menu")
        }
        app.typeKey(.escape, modifierFlags: [])

        menuBar.menuBarItems["Edit"].click()
        XCTAssertTrue(app.menuItems["Undo"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.menuItems["Redo"].exists)
        app.typeKey(.escape, modifierFlags: [])

        menuBar.menuBarItems["Export"].click()
        XCTAssertTrue(app.menuItems["Export Video…"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.menuItems["Export Captions (SRT)…"].exists)
        XCTAssertTrue(app.menuItems["Export EDL…"].exists)
        XCTAssertTrue(app.menuItems["Export FCPXML…"].exists)
        app.typeKey(.escape, modifierFlags: [])
    }

    @MainActor
    func testMenuUndoRestoresTimeline() throws {
        let fixtureURL = try TestMovieFixture.makeMovie()
        defer { try? FileManager.default.removeItem(at: fixtureURL) }
        let app = launchApp()
        app.buttons["toolbar.import"].click()
        selectFile(at: fixtureURL, in: app)
        XCTAssertTrue(app.staticTexts["ui-test-movie"].waitForExistence(timeout: 15))
        app.buttons["media.add"].firstMatch.click()
        let timelineClips = app.descendants(matching: .any).matching(identifier: "timeline.videoClip")
        XCTAssertTrue(timelineClips.firstMatch.waitForExistence(timeout: 15))

        app.menuBars.menuBarItems["Edit"].click()
        app.menuItems["Undo"].click()

        XCTAssertTrue(waitUntil { timelineClips.count == 0 })
    }
}
