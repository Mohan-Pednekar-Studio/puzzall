import XCTest

final class CalibratedDifficultyUITests: XCTestCase {
    @MainActor
    func testAtlasOffersEveryLevelAndKeepsCertifiedAccess() {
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
        XCTAssertTrue(solar.exists)
        XCTAssertFalse(solar.isEnabled)
        // Latin Square is certified up to Solar; the extra levels are still offered, in order.
        for extra in ["new-game-medium","new-game-hard","new-game-expert"] {
            XCTAssertTrue(app.buttons[extra].exists, extra)
            XCTAssertFalse(app.buttons[extra].isEnabled, extra)
        }
        app.closeSheet()
        let shape = app.buttons["free-play-shapeFit"]
        app.assertReachable(shape,"Shape Fit")
        shape.tap()
        XCTAssertTrue(solar.waitForExistence(timeout:5) && solar.isHittable)
        XCTAssertTrue(solar.isEnabled, "Shape Fit's first certified level needs no prerequisite")
        XCTAssertTrue(lunar.exists)
        let stellar = app.buttons["new-game-medium"]
        XCTAssertTrue(stellar.exists)
        XCTAssertFalse(stellar.isEnabled)
    }
}
