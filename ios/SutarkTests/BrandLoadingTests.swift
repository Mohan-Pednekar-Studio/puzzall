import XCTest
@testable import Sutark

final class BrandLoadingTests: XCTestCase {
    func testOnlyReadyMilestoneReachesFullBrandAndFinishIsBounded() {
        let stages = BrandLoadMilestone.allCases
        XCTAssertEqual(stages.map(\.reveal), [0.10, 0.24, 0.44, 0.66, 0.83, 1.0])
        XCTAssertTrue(stages.dropLast().allSatisfy { $0.reveal < 1 })
        XCTAssertEqual(stages.last, .ready)
        XCTAssertGreaterThanOrEqual(BrandLoadMilestone.finishDuration, 0.20)
        XCTAssertLessThanOrEqual(BrandLoadMilestone.finishDuration, 0.35)
    }

    func testAuthoredRevealCurvesAreBoundedMonotonicAndOnlyAdvanceEarnedStages() {
        let samples = (0...1000).map { Double($0) / 1000 }
        for curve in [BrandRevealMotion.smooth, BrandRevealMotion.word, BrandRevealMotion.finalMark,
                      { BrandRevealMotion.node($0, at: 0.94) }] {
            let values = samples.map(curve)
            XCTAssertEqual(values.first!, 0, accuracy: 1e-10)
            XCTAssertEqual(values.last!, 1, accuracy: 1e-10)
            XCTAssertTrue(values.allSatisfy { (0.0...1.0).contains($0) })
            XCTAssertTrue(zip(values, values.dropFirst()).allSatisfy { pair in pair.0 <= pair.1 })
        }
        XCTAssertEqual(BrandRevealMotion.nonreadyTarget(previous: 0.44, earned: 0.24), 0.44)
        XCTAssertEqual(BrandRevealMotion.nonreadyTarget(previous: 0.24, earned: 0.66), 0.66)
        XCTAssertEqual(BrandRevealMotion.nonreadyTarget(previous: 1, earned: 0.24), 0.83)
        XCTAssertLessThanOrEqual(BrandRevealMotion.milestoneDuration, BrandLoadMilestone.finishDuration)
        XCTAssertEqual(BrandRevealMotion.finalMark(0.95), 0)
    }
}
