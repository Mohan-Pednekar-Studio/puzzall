import XCTest

/// Discovery from the player's side: Atlas shows a small collection, and the rest points to the
/// frontier in Odyssey.
final class DiscoveryUITests: XCTestCase {
    @MainActor
    func testAtlasPointsToTheFrontier() {
        continueAfterFailure = false
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-discovery-preview", "-isolated-ui-test-profile",
                                UUID().uuidString, "-test-store", "-reset-test-store"]
        app.launch()
        app.openTab("Atlas")
        let count = app.staticTexts["atlas-discovered-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        XCTAssertEqual(count.label, "6 of 23 puzzles discovered")
        attachScreenshot(app, "atlas-discovery")
        app.assertReachable(app.buttons["free-play-shelf-sudoku"], "a starting puzzle")
        XCTAssertFalse(app.buttons["free-play-shelf-takuzu"].exists)
        app.scrollToTop()
        app.buttons["atlas-open-frontier"].tap()
        XCTAssertTrue(app.staticTexts["frontier-progress"].waitForExistence(timeout: 10),
                      "the frontier opens in Odyssey")
        attachScreenshot(app, "discovery-frontier")
        XCTAssertFalse(app.buttons["frontier-explore-takuzu"].exists, "nothing is charted without mastery")
    }
}
