import AVFoundation
import XCTest

final class EditReadyUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        app.activate()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 15))
        return app
    }

    @MainActor
    func testInspectorAndZoomControls() throws {
        let app = launchApp()

        XCTAssertTrue(app.staticTexts["MEDIA"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["AGENT"].exists)
        XCTAssertTrue(app.staticTexts["TIMELINE"].exists)

        app.buttons["inspector.toggle"].click()
        XCTAssertTrue(waitUntil { !app.staticTexts["AGENT"].exists })

        app.buttons["inspector.toggle"].click()
        XCTAssertTrue(app.staticTexts["AGENT"].waitForExistence(timeout: 5))

        let zoomLabel = app.staticTexts["timeline.zoomLabel"]
        app.buttons["timeline.zoomIn"].click()
        XCTAssertTrue(waitUntil { (zoomLabel.value as? String) == "125%" })
        app.buttons["timeline.zoomOut"].click()
        XCTAssertTrue(waitUntil { (zoomLabel.value as? String) == "100%" })

        XCTAssertTrue(app.buttons["transport.play"].exists)
        XCTAssertTrue(app.buttons["transport.captions"].exists)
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
        let exportVideoItem = app.menuItems["Export Video…"]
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
        XCTAssertTrue(timelineClips.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(timelineClips.count, 1)

        let slider = app.sliders["transport.slider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        slider.adjust(toNormalizedSliderPosition: 0.5)
        app.buttons["timeline.split"].click()
        XCTAssertTrue(waitUntil { timelineClips.count == 2 })

        app.menuButtons["toolbar.export"].click()
        app.menuItems["Export Video…"].click()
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

    private func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        return condition()
    }

    private func selectFile(at url: URL, in app: XCUIApplication) {
        let panel = app.sheets["open-panel"]
        XCTAssertTrue(panel.waitForExistence(timeout: 10))
        app.typeKey("g", modifierFlags: [.command, .shift])
        let goField = app.sheets.textFields.firstMatch
        XCTAssertTrue(goField.waitForExistence(timeout: 5))
        goField.typeText(url.path)
        app.typeKey(.return, modifierFlags: [])
        let openButton = panel.buttons["OKButton"]
        XCTAssertTrue(openButton.waitForExistence(timeout: 5))
        XCTAssertTrue(waitUntil { openButton.isEnabled })
        openButton.click()
        XCTAssertTrue(waitUntil { !panel.exists })
    }

    private func saveFile(named fileName: String, in app: XCUIApplication) throws -> URL {
        let panel = app.dialogs["save-panel"]
        XCTAssertTrue(panel.waitForExistence(timeout: 10))
        let destination = FileManager.default.temporaryDirectory
        app.typeKey("g", modifierFlags: [.command, .shift])
        let goField = app.sheets.textFields.firstMatch
        XCTAssertTrue(goField.waitForExistence(timeout: 5))
        goField.typeText(destination.path)
        app.typeKey(.return, modifierFlags: [])

        let nameField = panel.textFields["saveAsNameTextField"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.click()
        nameField.typeKey("a", modifierFlags: [.command])
        nameField.typeText(fileName)

        let saveButton = panel.buttons["OKButton"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5))
        saveButton.click()
        XCTAssertTrue(waitUntil { !panel.exists })
        return destination.appendingPathComponent(fileName)
    }
}

private enum TestMovieFixture {
    static func makeMovie() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ui-test-movie.mov")
        try? FileManager.default.removeItem(at: url)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: 160,
                AVVideoHeightKey: 120
            ]
        )
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: 160,
                kCVPixelBufferHeightKey as String: 120
            ]
        )
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? FixtureError.writeFailed }
        writer.startSession(atSourceTime: .zero)
        for frame in 0..<60 {
            while !input.isReadyForMoreMediaData {
                usleep(1_000)
            }
            guard adaptor.append(try makePixelBuffer(), withPresentationTime: CMTime(value: Int64(frame), timescale: 30)) else {
                throw writer.error ?? FixtureError.writeFailed
            }
        }
        input.markAsFinished()
        let semaphore = DispatchSemaphore(value: 0)
        writer.finishWriting { semaphore.signal() }
        semaphore.wait()
        guard writer.status == .completed else { throw writer.error ?? FixtureError.writeFailed }
        return url
    }

    private static func makePixelBuffer() throws -> CVPixelBuffer {
        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            160,
            120,
            kCVPixelFormatType_32BGRA,
            nil,
            &pixelBuffer
        )
        guard status == kCVReturnSuccess, let pixelBuffer else { throw FixtureError.writeFailed }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        if let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) {
            memset(baseAddress, 0x50, CVPixelBufferGetDataSize(pixelBuffer))
        }
        return pixelBuffer
    }

    private enum FixtureError: Error {
        case writeFailed
    }
}
