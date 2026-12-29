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
        let wordmark = app.descendants(matching: .any)["today-brand-wordmark"]
        app.assertOnScreen(wordmark, "Approved decorative name lands in Today header")
        XCTAssertEqual(wordmark.label, "PentaStellar")
        let next = app.buttons["daily-futoshiki"]
        app.assertOnScreen(next, "Playable Daily after the loading reveal")
        let status = app.descendants(matching: .any)["token-bank"]
        let hasShoulder = status.exists && status.elementType == .button
        app.openTab("Profile")
        let streak = app.descendants(matching: .any)["profile-streak-readout"]
        if hasShoulder {
            XCTAssertTrue(streak.waitForExistence(timeout: 5))
            XCTAssertTrue(streak.label.contains("day streak"))
            XCTAssertLessThan(streak.frame.midX, app.windows.firstMatch.frame.midX)
            XCTAssertFalse(app.descendants(matching: .any)["daily-stardust"].exists)
        } else {
            XCTAssertFalse(streak.exists)
        }
        app.openTab("Today")
        XCTAssertTrue(app.descendants(matching: .any)["daily-stardust"].waitForExistence(timeout: 5))
        XCTAssertFalse(streak.exists)
    }

    @MainActor
    func testMissingMembershipPricesKeepAllOffersVisibleAndDisabled() {
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-sample-dailies", "0", "-test-store", "-reset-test-store", "-sample-membership-products-unavailable"]
        app.launch()
        app.openTab("Profile")
        let plans = app.buttons["profile-plus"]
        XCTAssertTrue(plans.waitForExistence(timeout: 10))
        plans.tap()
        let free = app.descendants(matching: .any)["membership-tier-free"]
        let eternity = app.descendants(matching: .any)["membership-tier-eternity"]
        let infinity = app.descendants(matching: .any)["membership-tier-infinity"]
        XCTAssertTrue(free.waitForExistence(timeout: 10))
        XCTAssertTrue(eternity.exists && infinity.exists)
        if !app.hasVerticalTabRail, free.frame.midX < eternity.frame.midX {
            XCTAssertEqual(free.frame.minY, eternity.frame.minY, accuracy: 1)
            XCTAssertEqual(eternity.frame.minY, infinity.frame.minY, accuracy: 1)
            XCTAssertEqual(free.frame.height, infinity.frame.height, accuracy: 1)
        }
        for id in ["odyssey-buy", "plus-yearly", "plus-monthly"] {
            let offer = app.buttons[id]
            XCTAssertTrue(offer.waitForExistence(timeout: 5))
            XCTAssertFalse(offer.isEnabled)
            XCTAssertTrue(offer.label.contains("Price unavailable") || offer.label.contains("Loading price"))
        }
        let retry = app.buttons["membership-retry-prices"]
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
    }
}
