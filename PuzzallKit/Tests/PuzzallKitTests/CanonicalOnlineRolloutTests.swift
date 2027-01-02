import XCTest
@testable import PuzzallKit

final class CanonicalOnlineRolloutTests: XCTestCase {
    func testWatchLocalPracticeCannotBeUsedWhenOnlineEnabled() {
        XCTAssertTrue(CanonicalOnlineRollout.allowsLocalWatchPractice(onlineEnabled: false))
        XCTAssertFalse(CanonicalOnlineRollout.allowsLocalWatchPractice(onlineEnabled: true))
        XCTAssertFalse(CanonicalOnlineRollout.allowsLocalWatchPractice(onlineEnabled: false, forceLock: true))
        XCTAssertFalse(CanonicalOnlineRollout.allowsLocalWatchPractice(onlineEnabled: true, forceLock: true))
    }
}
