import XCTest
@testable import PuzzallKit

final class ProfileFriendActivityTests: XCTestCase {
    func testCountsOnlyConfirmedIncomingActionableTurns() throws {
        let current = try XCTUnwrap(SocialAccountScope(identity: "test-a", revision: 3))
        let old = try XCTUnwrap(SocialAccountScope(identity: "test-a", revision: 1))
        let other = try XCTUnwrap(SocialAccountScope(identity: "test-b", revision: 3))
        func turn(_ scope: SocialAccountScope, action: Bool = true, sent: Bool = false,
                  finished: Bool = false) -> ProfileFriendActivity.Turn {
            .init(scope: scope, requiresPlayer: action, sentByPlayer: sent, finished: finished)
        }
        let turns = [turn(current), turn(current), turn(current, action: false),
                     turn(current, sent: true), turn(current, finished: true),
                     turn(old), turn(other)]
        XCTAssertEqual(ProfileFriendActivity.count(current: current, confirmed: current, turns: turns), 2)
        XCTAssertEqual(ProfileFriendActivity.count(current: current, confirmed: current, turns: []), 0)
        XCTAssertNil(ProfileFriendActivity.count(current: current, confirmed: old, turns: turns))
        XCTAssertNil(ProfileFriendActivity.count(current: current, confirmed: other, turns: turns))
        XCTAssertNil(ProfileFriendActivity.count(current: current, confirmed: nil, turns: turns))
        XCTAssertNil(ProfileFriendActivity.count(current: nil, confirmed: current, turns: turns))
    }
}
