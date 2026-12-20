import XCTest

final class AgentInspectorUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAgentExecutesSupportedRequest() throws {
        let app = launchApp()
        let field = app.textFields["Message to the agent"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.click()
        field.typeText("Turn captions on")

        app.buttons["agent.send"].click()

        let reply = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "Turned captions on.")
        ).firstMatch
        XCTAssertTrue(reply.waitForExistence(timeout: 10))
        XCTAssertTrue(
            app.descendants(matching: .any).matching(
                NSPredicate(format: "label CONTAINS %@", "You: Turn captions on")
            ).firstMatch.exists
        )
    }

    @MainActor
    func testAgentUnsupportedRequestListsCapabilities() throws {
        let app = launchApp()
        let field = app.textFields["Message to the agent"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.click()
        field.typeText("Make it cinematic")

        app.buttons["agent.send"].click()

        let reply = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "I can't do that yet")
        ).firstMatch
        XCTAssertTrue(reply.waitForExistence(timeout: 10))
    }
}
