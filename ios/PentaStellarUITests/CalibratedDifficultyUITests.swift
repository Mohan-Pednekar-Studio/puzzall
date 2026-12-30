import XCTest

final class CalibratedDifficultyUITests: XCTestCase {
    @MainActor
    func testAtlasShowsOnlyCertifiedBandsAndStartsAtItsOwnFirstTier() {
        continueAfterFailure = false
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-calibrated-difficulty-preview","-isolated-ui-test-profile",
                                UUID().uuidString,"-test-store","-reset-test-store"]
        app.launch()
        app.openTab("Atlas")
        let shelf = app.buttons["worlds-free-play"]
        app.assertReachable(shelf,"Atlas free play")
        shelf.tap()
        let latin = app.buttons["free-play-latinSquare"]
        app.assertReachable(latin,"Latin Square")
        latin.tap()
        let lunar = app.buttons["new-game-beginner"]
        let solar = app.buttons["new-game-easy"]
        XCTAssertTrue(lunar.waitForExistence(timeout:10) && lunar.isHittable)
        XCTAssertTrue(solar.exists && solar.isHittable)
        XCTAssertFalse(solar.isEnabled)
        XCTAssertFalse(app.buttons["new-game-medium"].exists)
        XCTAssertFalse(app.buttons["new-game-hard"].exists)
        XCTAssertFalse(app.buttons["new-game-expert"].exists)
        app.closeSheet()
        let shape = app.buttons["free-play-shapeFit"]
        app.assertReachable(shape,"Shape Fit")
        shape.tap()
        XCTAssertTrue(solar.waitForExistence(timeout:5) && solar.isHittable)
        XCTAssertTrue(solar.isEnabled, "Solar-start puzzles have no imaginary Lunar prerequisite")
        XCTAssertFalse(lunar.exists)
        let stellar = app.buttons["new-game-medium"]
        XCTAssertTrue(stellar.exists && stellar.isHittable)
        XCTAssertFalse(stellar.isEnabled)
    }
}
