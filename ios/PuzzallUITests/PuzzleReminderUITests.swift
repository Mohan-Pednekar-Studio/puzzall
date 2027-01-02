import XCTest

final class PuzzleReminderUITests: XCTestCase {
    @MainActor
    func testOrdinarySaveShowsContextButNotificationsAreOptIn() {
        continueAfterFailure = false
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-isolated-ui-test-profile", UUID().uuidString, "-test-store", "-reset-test-store"]
        app.launch()
        app.waitForGameLanding()
        // First launch is never interrupted by a notification-permission prompt.
        let today = app.tabButton("Today")
        XCTAssertTrue(today.waitForExistence(timeout: 20) && today.isHittable)
        let status = app.descendants(matching: .any)["today-reminder-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 15))
        XCTAssertTrue(status.label.contains("ready to play"))
        let daily = app.buttons["daily-sudoku"]
        app.assertReachable(daily, "Daily puzzle")
        daily.tap()
        let lastCell = app.descendants(matching: .any)["number-grid-cell-80"]
        XCTAssertTrue(lastCell.waitForExistence(timeout: 30))
        app.dismissFirstRules()
        app.enterOneNumber()
        let undo = app.buttons["game-tool-undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 15))
        // Existence alone does not establish a move: the Undo button is
        // present but disabled before the first real entry.
        app.waitForPlayable(undo)
        app.open(URL(string: "puzzall://today")!)
        // A system deep link may reopen the app through the brand intro.
        // Wait for the actual visible landing, not merely the early tab AX.
        app.waitForGameLanding()
        XCTAssertTrue(today.waitForExistence(timeout: 10) && today.isHittable)
        XCTAssertTrue(daily.waitForExistence(timeout: 10) && daily.isHittable)
        XCTAssertFalse(undo.exists)
        // The existing resume remains visible; the landing did not discard the game.
        let resume = app.buttons["today-continue"]
        app.assertReachable(resume, "Resume Daily")
        app.openTab("Profile")
        let settings = app.buttons["profile-settings"]
        app.assertReachable(settings, "Settings")
        settings.tap()
        let reminders = app.buttons["settings-puzzle-reminders"]
        for _ in 0..<5 where !reminders.isHittable { app.swipeUp() }
        XCTAssertTrue(reminders.waitForExistence(timeout: 5) && reminders.isHittable)
        XCTAssertEqual(reminders.value as? String, "Off")
        XCTAssertFalse(app.descendants(matching: .any)["settings-reminder-time"].exists)
        XCTAssertFalse(app.buttons["settings-reminder-watch-tap"].exists)
        XCTAssertFalse(app.staticTexts["settings-reminder-watch-disclosure"].exists)
    }
}
