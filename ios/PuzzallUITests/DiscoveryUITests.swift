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
    func testAtlasSearchFindsDiscoveredPuzzlesWithoutRevealingHiddenFamilies() {
        continueAfterFailure = false
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-discovery-preview", "-isolated-ui-test-profile",
                                UUID().uuidString, "-test-store", "-reset-test-store"]
        app.launch()
        app.openTab("Atlas")
        let field = app.textFields["catalogue-search"]
        app.waitForPlayable(field)
        field.tap()
        field.typeText("SUDOKU")
        field.typeText("\n")
        let typed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (field.value as? String)?.uppercased() == "SUDOKU"
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [typed], timeout: 20), .completed,
                       "the actual search field contains the typed query")
        let sudoku = app.buttons["free-play-shelf-sudoku"]
        if !sudoku.exists || !sudoku.isHittable { app.scrollToTop() }
        app.waitForPlayable(sudoku, timeout: 30)
        app.assertOnScreen(sudoku, "the discovered search result")
        XCTAssertFalse(app.buttons["free-play-shelf-magicSquare"].exists)
        XCTAssertFalse(app.buttons["atlas-undiscovered-takuzu"].exists,
                       "Unrevealed silhouettes do not appear in search results")
        attachScreenshot(app, "atlas-search-discovered")
        sudoku.tap()
        XCTAssertTrue(app.buttons["new-game-beginner"].waitForExistence(timeout: 10),
                      "Search opens the existing difficulty selection")
        app.closeSheet()

        let clear = app.buttons["catalogue-search-clear"]
        app.waitForPlayable(clear)
        clear.tap()
        app.waitForPlayable(field)
        field.tap()
        field.typeText("Binary Puzzle")
        field.typeText("\n")
        XCTAssertFalse(app.buttons["free-play-shelf-takuzu"].exists,
                       "Knowing an undiscovered name never grants access")
        XCTAssertFalse(app.buttons["atlas-undiscovered-takuzu"].exists)
        app.waitForPlayable(clear)
        clear.tap()
        app.waitForPlayable(field)
        field.tap()
        field.typeText("zzzz-no-such-puzzle")
        field.typeText("\n")
        XCTAssertTrue(app.descendants(matching: .any)["catalogue-search-empty"].waitForExistence(timeout: 5))
        app.waitForPlayable(clear)
        clear.tap()
        XCTAssertTrue(app.staticTexts["atlas-discovered-count"].waitForExistence(timeout: 5),
                      "Clear restores the actual discovery page")
        XCTAssertFalse(app.buttons["free-play-shelf-takuzu"].exists)
    }

    @MainActor
    func testOpenAtlasSearchUsesActualFamilyAndNamedCollection() {
        continueAfterFailure = false
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-isolated-ui-test-profile", UUID().uuidString, "-test-store", "-reset-test-store"]
        app.launch()
        app.openTab("Atlas")
        let field = app.textFields["catalogue-search"]
        app.waitForPlayable(field)
        field.tap()
        field.typeText("binary puzzle")
        field.typeText("\n")
        let result = app.buttons["free-play-shelf-takuzu"]
        app.waitForPlayable(result)
        XCTAssertFalse(app.buttons["free-play-shelf-sudoku"].exists)
        result.tap()
        XCTAssertTrue(app.buttons["new-game-beginner"].waitForExistence(timeout: 10))
        app.closeSheet()
        let clear = app.buttons["catalogue-search-clear"]
        app.waitForPlayable(clear)
        clear.tap()
        app.waitForPlayable(field)
        field.tap()
        field.typeText("grand tour")
        field.typeText("\n")
        app.waitForPlayable(app.buttons["pack-grand-tour"])
        XCTAssertFalse(app.buttons["free-play-shelf-sudoku"].exists)
        app.waitForPlayable(clear)
        clear.tap()
        app.waitForPlayable(app.buttons["worlds-free-play"])
        app.buttons["worlds-free-play"].tap()
        let fullSearch = app.textFields["catalogue-search"]
        app.waitForPlayable(fullSearch)
        fullSearch.tap()
        fullSearch.typeText("futoshiki")
        fullSearch.typeText("\n")
        app.waitForPlayable(app.buttons["free-play-futoshiki"])
        XCTAssertFalse(app.buttons["free-play-sudoku"].exists)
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
