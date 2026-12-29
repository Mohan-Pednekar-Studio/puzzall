import XCTest

final class ProfileFriendActivityUITests: XCTestCase {
    @MainActor
    func testSignedOutFriendsRouteShowsNoInventedTurnCount() {
        let app = XCUIApplication.onTestDay()
        app.launch()
        app.openTab("Profile")
        let friends = app.buttons["profile-friends"]
        for _ in 0..<6 {
            if friends.exists && friends.isHittable { break }
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(friends.waitForExistence(timeout: 5) && friends.isHittable)
        XCTAssertEqual(friends.label, "Friends")
        friends.tap()
        XCTAssertTrue(app.staticTexts["Sign in to Game Center in the Settings app to play with friends."]
            .waitForExistence(timeout: 5))
    }
}
