import XCTest
@testable import Sutark

final class BrandLoadingTests: XCTestCase {
    func testNominalIntroCompletesIndependentlyOfLoadingAndHoldsWithoutEntry() {
        let motion = BrandIntroMotion(now: 100)
        XCTAssertEqual(motion.progress(at: 100), 0)
        XCTAssertEqual(motion.progress(at: 101.30), 0.5, accuracy: 1e-10)
        XCTAssertEqual(motion.progress(at: 102.60), 1, accuracy: 1e-10)
        XCTAssertEqual(motion.progress(at: 108), 1)
        XCTAssertFalse(BrandIntroMotion.canEnter(ready: false, introComplete: true, visible: true,
                                                 active: true, alreadyFinished: false))
    }

    func testEarlyImmediateAndLateReadyNeverExtendIntroOrJumpAtRetarget() {
        for time in [0.0, 0.5, 1.3, 2.45, 2.60, 4.0] {
            var motion = BrandIntroMotion(now: 0)
            let before = motion.progress(at: time)
            motion.accelerate(at: time)
            XCTAssertEqual(motion.progress(at: time), before, accuracy: 1e-10)
            let remaining = motion.remaining(at: time)
            XCTAssertLessThanOrEqual(remaining, BrandIntroMotion.acceleratedDuration + 1e-10)
            let samples = (0...100).map { motion.progress(at: time + remaining * Double($0) / 100) }
            XCTAssertTrue(samples.allSatisfy { (0.0...1.0).contains($0) })
            XCTAssertTrue(zip(samples, samples.dropFirst()).allSatisfy { pair in pair.0 <= pair.1 })
            XCTAssertEqual(samples.last!, 1, accuracy: 1e-10)
            XCTAssertEqual(motion.progress(at: time + remaining + 10), 1)
        }
    }

    func testReadyAndVisibleActiveGenerationGatePreventsDuplicateOrStaleFinish() {
        XCTAssertFalse(BrandIntroMotion.canEnter(ready: true, introComplete: false, visible: true,
                                                 active: true, alreadyFinished: false))
        XCTAssertFalse(BrandIntroMotion.canEnter(ready: true, introComplete: true, visible: false,
                                                 active: true, alreadyFinished: false))
        XCTAssertFalse(BrandIntroMotion.canEnter(ready: true, introComplete: true, visible: true,
                                                 active: false, alreadyFinished: false))
        XCTAssertFalse(BrandIntroMotion.canEnter(ready: true, introComplete: true, visible: true,
                                                 active: true, alreadyFinished: true))
        XCTAssertTrue(BrandIntroMotion.canEnter(ready: true, introComplete: true, visible: true,
                                                active: true, alreadyFinished: false))
    }

    func testCinematicLayersFollowApprovedOrderAndRemainMonotonic() {
        let samples = (0...1000).map { Double($0) / 1000 }
        let curves: [(Double) -> Double] = [BrandRevealMotion.constellation, BrandRevealMotion.roman,
            BrandRevealMotion.hindi, BrandRevealMotion.descriptor, BrandRevealMotion.accents,
            BrandRevealMotion.finalMark, { BrandRevealMotion.node($0, at: 0.94) }]
        for curve in curves {
            let values = samples.map(curve)
            XCTAssertEqual(values.first!, 0, accuracy: 1e-10)
            XCTAssertEqual(values.last!, 1, accuracy: 1e-10)
            XCTAssertTrue(values.allSatisfy { (0.0...1.0).contains($0) })
            XCTAssertTrue(zip(values, values.dropFirst()).allSatisfy { pair in pair.0 <= pair.1 })
        }
        XCTAssertEqual(BrandRevealMotion.roman(0.40), 0)
        XCTAssertEqual(BrandRevealMotion.constellation(0.50), 1)
        XCTAssertGreaterThan(BrandRevealMotion.roman(0.60), 0)
        XCTAssertEqual(BrandRevealMotion.hindi(0.70), 0)
        XCTAssertEqual(BrandRevealMotion.descriptor(0.85), 0)
        XCTAssertEqual(BrandRevealMotion.accents(0.89), 0)
    }
}
