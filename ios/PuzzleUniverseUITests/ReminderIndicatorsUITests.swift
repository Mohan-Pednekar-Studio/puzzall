import XCTest

/// Exercises the actual Today and practice League controls. Fixtures seed
/// ordinary visible UI states; no reminder bypass or test-only action exists.
final class ReminderIndicatorsUITests: XCTestCase {
    @MainActor
    func testAvailabilityMarksKeepDailyAndPracticeControlsPlayable() {
        continueAfterFailure = false
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-sample-dailies", "1", "-test-store", "-reset-test-store"]
        app.launch()

        let completed = app.buttons["daily-sudoku"]
        let available = app.buttons["daily-futoshiki"]
        let lunar = app.buttons["daily-level-beginner"]
        let solar = app.buttons["daily-level-easy"]
        XCTAssertTrue(completed.waitForExistence(timeout: 10) && completed.isHittable)
        XCTAssertTrue(completed.label.contains("completed"))
        XCTAssertFalse(completed.label.contains("available today"))
        let eligible = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "available today"), object: available)
        wait(for: [eligible], timeout: 15)
        app.assertOnScreen(available, "Actual unfinished Daily puzzle")
        XCTAssertTrue(lunar.label.contains("4 available today"))
        XCTAssertTrue(solar.label.contains("locked"))
        XCTAssertFalse(solar.label.contains("available today"))
        // Looking at a locked tier remains navigation, not puzzle admission.
        solar.tap()
        XCTAssertTrue(app.descendants(matching: .any)["daily-locked-easy"].waitForExistence(timeout: 5))
        lunar.tap()
        XCTAssertTrue(available.waitForExistence(timeout: 5) && available.isHittable)

        app.openTab("League")
        let play = app.buttons["league-play"]
        app.assertReachable(play, "Available practice puzzle")
        XCTAssertEqual(play.value as? String, "Practice puzzle available")
        play.tap()
        XCTAssertTrue(app.descendants(matching: .any)["league-game-label"].waitForExistence(timeout: 30))
        app.dismissFirstRules()
        let start = app.buttons["league-start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5) && start.isHittable)
    }

    @MainActor
    func testSolvedPracticePuzzleHasNoReminderOnFasterRetry() {
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-sample-dailies", "0", "-sample-league", "planet",
                                "-sample-league-played", "-test-store", "-reset-test-store"]
        app.launch()
        app.openTab("League")
        let retry = app.buttons["league-play"]
        app.assertReachable(retry, "Existing faster practice retry")
        XCTAssertTrue(retry.label.contains("faster time"))
        XCTAssertFalse((retry.value as? String ?? "").contains("available"))
    }
}
