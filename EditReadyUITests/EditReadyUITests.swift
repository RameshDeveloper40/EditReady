//
//  EditReadyUITests.swift
//  EditReadyUITests
//
//  Created by Gadagoju Ramesh on 19/12/26.
//

import XCTest

final class EditReadyUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testInspectorAndZoomControls() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["MEDIA"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["AGENT"].exists)
        XCTAssertTrue(app.staticTexts["TIMELINE"].exists)

        app.buttons["inspector.toggle"].click()
        XCTAssertFalse(app.staticTexts["AGENT"].exists)

        app.buttons["inspector.toggle"].click()
        XCTAssertTrue(app.staticTexts["AGENT"].waitForExistence(timeout: 2))

        app.buttons["Zoom In"].click()
        XCTAssertTrue(app.staticTexts["125%"].waitForExistence(timeout: 2))
        app.buttons["Zoom Out"].click()
        XCTAssertTrue(app.staticTexts["100%"].waitForExistence(timeout: 2))

        XCTAssertTrue(app.buttons["transport.play"].exists)
        XCTAssertTrue(app.buttons["transport.captions"].exists)
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
