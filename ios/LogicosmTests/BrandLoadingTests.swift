import XCTest
@testable import Logicosm

final class BrandLoadingTests: XCTestCase {
    func testOnlyReadyMilestoneReachesFullBrandAndFinishIsBounded() {
        let stages = BrandLoadMilestone.allCases
        XCTAssertEqual(stages.map(\.reveal), [0.10, 0.24, 0.44, 0.66, 0.83, 1.0])
        XCTAssertTrue(stages.dropLast().allSatisfy { $0.reveal < 1 })
        XCTAssertEqual(stages.last, .ready)
        XCTAssertGreaterThanOrEqual(BrandLoadMilestone.finishDuration, 0.20)
        XCTAssertLessThanOrEqual(BrandLoadMilestone.finishDuration, 0.35)
    }
}
