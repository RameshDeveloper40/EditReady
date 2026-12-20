import XCTest

final class MediaTimelineUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testMediaRowSingleClickSelectsAndDoubleClickAdds() throws {
        let fixtureURL = try TestMovieFixture.makeMovie()
        defer { try? FileManager.default.removeItem(at: fixtureURL) }
        let app = launchApp()
        app.buttons["toolbar.import"].click()
        selectFile(at: fixtureURL, in: app)

        let row = app.descendants(matching: .any).matching(identifier: "media.row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        let timelineClips = app.descendants(matching: .any).matching(identifier: "timeline.videoClip")

        row.click()

        XCTAssertTrue(waitUntil { row.isSelected })
        XCTAssertEqual(timelineClips.count, 0)

        row.doubleClick()

        XCTAssertTrue(waitUntil { timelineClips.count == 1 })
    }

    @MainActor
    func testAudioAssetAddLandsOnAudioTrack() throws {
        let fixtureURL = try TestMovieFixture.makeAudio()
        defer { try? FileManager.default.removeItem(at: fixtureURL) }
        let app = launchApp()
        app.buttons["toolbar.import"].click()
        selectFile(at: fixtureURL, in: app)
        XCTAssertTrue(app.staticTexts["ui-test-audio"].waitForExistence(timeout: 15))

        app.buttons["media.add"].firstMatch.click()

        let audioClips = app.descendants(matching: .any).matching(identifier: "timeline.audioClip")
        XCTAssertTrue(audioClips.firstMatch.waitForExistence(timeout: 15))
        XCTAssertEqual(audioClips.count, 1)
        let videoClips = app.descendants(matching: .any).matching(identifier: "timeline.videoClip")
        XCTAssertEqual(videoClips.count, 0)
    }

    @MainActor
    func testAudioLaneHintDescribesAvailableActions() throws {
        let app = launchApp()

        XCTAssertTrue(app.staticTexts["A1"].waitForExistence(timeout: 10))
        XCTAssertTrue(
            app.staticTexts[
                "Select an audio asset and press Add, or right-click it and choose Add to Audio Track at Playhead."
            ].exists
        )
    }

    @MainActor
    func testHalfSetRangeCanBeCleared() throws {
        let fixtureURL = try TestMovieFixture.makeMovie()
        defer { try? FileManager.default.removeItem(at: fixtureURL) }
        let app = launchApp()
        app.buttons["toolbar.import"].click()
        selectFile(at: fixtureURL, in: app)
        XCTAssertTrue(app.staticTexts["ui-test-movie"].waitForExistence(timeout: 15))
        app.buttons["media.add"].firstMatch.click()
        XCTAssertTrue(waitUntil(timeout: 15) { app.buttons["timeline.markIn"].isEnabled })

        app.buttons["timeline.markIn"].click()

        let clearRange = app.buttons["timeline.clearRange"]
        XCTAssertTrue(clearRange.isEnabled)
        clearRange.click()
        XCTAssertTrue(waitUntil { !clearRange.isEnabled })
    }

    @MainActor
    func testPlayOnEmptyTimelineKeepsPlayLabel() throws {
        let app = launchApp()
        let play = app.buttons["transport.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        XCTAssertEqual(play.label, "Play")

        play.click()

        XCTAssertEqual(play.label, "Play")
    }
}
