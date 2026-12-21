import AVFoundation
import XCTest

extension XCTestCase {
    func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        // AppKit restores the previous session's saved state on launch. If the app last quit
        // with no windows open, restoration yields no window and the UI never appears.
        // -ApplePersistenceIgnoreState must precede any valueless flag: arguments are parsed
        // as NSUserDefaults pairs, so a lone -uiTesting would swallow it as its value.
        app.launchArguments = ["-ApplePersistenceIgnoreState", "YES", "-uiTesting"]
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 15))
        return app
    }

    func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        return condition()
    }

    func selectFile(at url: URL, in app: XCUIApplication) {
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

    func saveFile(named fileName: String, in app: XCUIApplication) throws -> URL {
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

    @discardableResult
    func importMovieFixture(in app: XCUIApplication, name: String = "ui-test-movie") throws -> URL {
        let fixtureURL = try TestMovieFixture.makeMovie()
        app.buttons["toolbar.import"].click()
        selectFile(at: fixtureURL, in: app)
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 15))
        return fixtureURL
    }

    @discardableResult
    func importAudioFixture(in app: XCUIApplication, name: String = "ui-test-audio") throws -> URL {
        let fixtureURL = try TestMovieFixture.makeAudio()
        app.buttons["toolbar.import"].click()
        selectFile(at: fixtureURL, in: app)
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 15))
        return fixtureURL
    }
}

enum TestMovieFixture {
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

    static func makeAudio() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ui-test-audio.caf")
        try? FileManager.default.removeItem(at: url)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1) else {
            throw FixtureError.writeFailed
        }
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44_100) else {
            throw FixtureError.writeFailed
        }
        buffer.frameLength = 44_100
        try file.write(from: buffer)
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
