import XCTest

final class PuzzleReminderUITests: XCTestCase {
    @MainActor
    func testOrdinarySaveShowsContextButNotificationsAreOptIn() {
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-sample-dailies", "0", "-test-store", "-reset-test-store"]
        app.launch()
        // First launch is never interrupted by a notification-permission prompt.
        let today = app.tabButton("Today")
        XCTAssertTrue(today.waitForExistence(timeout: 20) && today.isHittable)
        let status = app.descendants(matching: .any)["today-reminder-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 15))
        XCTAssertTrue(status.label.contains("ready to play"))
        app.openTab("Profile")
        let settings = app.buttons["profile-settings"]
        app.assertReachable(settings, "Settings")
        settings.tap()
        let reminders = app.buttons["settings-puzzle-reminders"]
        for _ in 0..<5 where !reminders.isHittable { app.swipeUp() }
        XCTAssertTrue(reminders.waitForExistence(timeout: 5) && reminders.isHittable)
        XCTAssertEqual(reminders.value as? String, "Off")
        XCTAssertFalse(app.descendants(matching: .any)["settings-reminder-time"].exists)
    }
}
