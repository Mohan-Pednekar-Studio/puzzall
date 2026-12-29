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
        XCTAssertTrue(app.descendants(matching: .any)["frontier-progress"].waitForExistence(timeout: 10),
                      "the frontier opens in Odyssey")
        attachScreenshot(app, "discovery-frontier")
        XCTAssertFalse(app.buttons["frontier-explore-takuzu"].exists, "nothing is charted without mastery")
        let practice = app.buttons["frontier-practice-atlas"]
        app.assertReachable(practice, "explicit next milestone action")
        practice.tap()
        XCTAssertTrue(count.waitForExistence(timeout: 10), "practice returns to the real Atlas")
        app.scrollToTop()
        app.buttons["atlas-open-frontier"].tap()
        let map = app.buttons["odyssey-cosmos-map"]
        app.assertReachable(map, "optional cosmos route")
        map.tap()
        XCTAssertTrue(app.buttons["expedition-planet-sudoku"].waitForExistence(timeout: 10))
        let back = app.buttons["odyssey-frontier"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(app.descendants(matching: .any)["frontier-progress"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testReadyDiscoveriesOfferChoiceAndStartTheActualFreePuzzle() {
        continueAfterFailure = false
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-discovery-preview", "-sample-world-mastery", "-isolated-ui-test-profile",
                                UUID().uuidString, "-test-store", "-reset-test-store"]
        app.launch()
        app.openTab("Atlas")
        app.scrollToTop()
        app.assertReachable(app.buttons["atlas-open-frontier"], "charted discoveries")
        app.buttons["atlas-open-frontier"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["frontier-progress"].waitForExistence(timeout: 10))
        let first = app.buttons["frontier-explore-takuzu"]
        app.assertReachable(first, "real first ready discovery")
        let alternative = app.buttons["frontier-explore-futoshiki"]
        app.assertReachable(alternative, "another reachable branch")
        alternative.tap()
        XCTAssertTrue(app.descendants(matching: .any)["number-grid-cell-0"].waitForExistence(timeout: 30),
                      "a real free discovery starts, not a payment screen")
        XCTAssertFalse(app.buttons["odyssey-buy"].exists)
    }
}
