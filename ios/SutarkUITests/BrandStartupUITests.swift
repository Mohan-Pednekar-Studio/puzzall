import XCTest

final class BrandStartupUITests: XCTestCase {
    @MainActor
    func testActualLocalSaveOpensTodayWithoutExtraTap() {
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-sample-dailies", "1", "-test-store", "-reset-test-store"]
        app.launch()
        let completed = app.buttons["daily-sudoku"]
        XCTAssertTrue(completed.waitForExistence(timeout: 15) && completed.isHittable)
        XCTAssertTrue(completed.label.contains("completed"), "The actual saved state is visible after launch")
        XCTAssertFalse(app.descendants(matching: .any)["brand-loading"].exists)
        let next = app.buttons["daily-futoshiki"]
        app.assertOnScreen(next, "Playable Daily after the loading reveal")
    }
}
