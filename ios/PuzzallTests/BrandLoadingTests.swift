import XCTest
@testable import Puzzall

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

    func testFullRevealIsNeverShortenedAndPausesInBackground() {
        var motion = BrandIntroMotion(now: 0)
        XCTAssertEqual(motion.remaining(at: 0), 2.6, accuracy: 1e-10)
        XCTAssertEqual(motion.progress(at: 1), 1 / 2.6, accuracy: 1e-10)
        motion.pause(at: 1)
        XCTAssertEqual(motion.progress(at: 20), 1 / 2.6, accuracy: 1e-10)
        motion.pause(at: 21)
        motion.resume(at: 30)
        XCTAssertEqual(motion.remaining(at: 30), 1.6, accuracy: 1e-10)
        XCTAssertEqual(motion.progress(at: 31.6), 1, accuracy: 1e-10)
        motion.resume(at: 100)
        XCTAssertEqual(motion.progress(at: 100), 1)
    }

    func testSweepUsesAllRealMeasuredTargetsAndRejectsMissingOrClippedOrbit() {
        let viewport = CGRect(x: 0, y: 0, width: 430, height: 932)
        let frame = CGRect(x: 20, y: 80, width: 80, height: 80)
        var pieces: [BrandLaunchPart: BrandLaunchPiece] = [
            .mark: .init(frame: frame), .wordmark: .init(frame: frame),
            .title: .init(frame: frame), .ring: .init(frame: frame),
            .middle: .init(frame: frame, art: .emblem(.beginner, glow: 0.4, locked: false))
        ]
        for index in 0..<5 {
            pieces[.planet(index)] = .init(frame: frame.offsetBy(dx: CGFloat(index * 20), dy: 100), art: .locked)
        }
        XCTAssertNotNil(BrandOrbitSweep(pieces: pieces, viewport: viewport))
        XCTAssertEqual(Set(BrandOrbitSweep.roles.filter { $0 >= 0 }), Set(0...5))
        let start = CGPoint(x: 10, y: 20), end = CGPoint(x: 200, y: 300)
        XCTAssertEqual(BrandOrbitSweep.point(from: start, to: end, progress: 0), start)
        XCTAssertEqual(BrandOrbitSweep.point(from: start, to: end, progress: 1), end)
        pieces[.planet(3)] = .init(frame: frame.offsetBy(dx: 500, dy: 0), art: .locked)
        XCTAssertNil(BrandOrbitSweep(pieces: pieces, viewport: viewport))
        pieces.removeValue(forKey: .planet(3))
        XCTAssertNil(BrandOrbitSweep(pieces: pieces, viewport: viewport))
    }

    func testSingleGlobalWordmarkUsesTightSplashLayerPosition() {
        let canvas = CGRect(x: 40, y: 80, width: 300, height: 157.25)
        let roman = BrandTitleScript.roman.sourceFrame(in: canvas)
        XCTAssertEqual(BrandTitleScript.allCases, [.roman])
        // The current Roman raster has alpha bounds (200,146)…(1000,427).
        // Its authored three-pixel padding gives the 806×287 crop, scaled 1:4.
        XCTAssertEqual(roman, CGRect(x: 89.25, y: 115.75, width: 201.5, height: 71.75))
        XCTAssertEqual(BrandTitleScript.roman.target, .title)
        XCTAssertEqual(roman.width / roman.height, BrandTitleScript.roman.aspect, accuracy: 1e-10)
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
            BrandRevealMotion.descriptor, BrandRevealMotion.accents,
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
        XCTAssertEqual(BrandRevealMotion.descriptor(0.85), 0)
        XCTAssertEqual(BrandRevealMotion.accents(0.89), 0)
    }
}
