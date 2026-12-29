import Foundation
import XCTest
@testable import PuzzleCore

final class CalibratedJourneyTests: XCTestCase {
    func testNewCosmosUsesOnlyActualSupportedLandingBandsWithoutReinterpretingV3() throws {
        let start: Int64 = 1798416000
        let old = ExpeditionCosmos(id:.journeyV3(started:start,galaxy:0))
        let id = ExpeditionCosmos.ID.journeyV4(started:start,galaxy:0)
        let fresh = ExpeditionCosmos(id:id)
        XCTAssertFalse(fresh.kinds.isEmpty)
        XCTAssertNotEqual(old.packID(for:.sudoku),fresh.packID(for:.sudoku))
        for kind in fresh.kinds {
            let tiers = fresh.siteDifficulties(for:kind)
            XCTAssertFalse(tiers.isEmpty)
            XCTAssertTrue(tiers.allSatisfy { CalibratedPuzzleGenerator.supports($0,for:kind) })
            XCTAssertEqual(ExpeditionCosmos.ID.parse(packID:fresh.packID(for:kind))?.id,id)
        }
        XCTAssertEqual(Set(fresh.kinds.flatMap { fresh.siteDifficulties(for:$0) }),Set(Difficulty.allCases))
        XCTAssertTrue((14_400...21_700).contains(fresh.estimatedWorkSeconds))
        let anomaly = try XCTUnwrap(JourneyAnomaly.pack(for:id)?.level(0))
        XCTAssertTrue(anomaly.usesCalibratedRecipe)
        XCTAssertTrue(CalibratedPuzzleGenerator.supports(anomaly.difficulty,for:anomaly.kind))
    }

    func testCalibratedInitialMapHasNewIdentityAndActualPlayableSeed() throws {
        let initial = ExpeditionCosmos(id:.calibratedCuratedV4)
        XCTAssertTrue(initial.id.isInitial)
        for kind in initial.kinds {
            XCTAssertTrue(initial.siteDifficulties(for:kind).allSatisfy {
                CalibratedPuzzleGenerator.supports($0,for:kind)
            })
        }
        let pack = try XCTUnwrap(initial.pack(for:.towerOfHanoi))
        let level = try XCTUnwrap(pack.level(0))
        let puzzle = try XCTUnwrap(level.resolvedPuzzle())
        XCTAssertEqual(puzzle.difficulty,level.difficulty)
        XCTAssertTrue(PuzzleValidator.validate(puzzle).isValid)
        XCTAssertEqual(Optional(puzzle),level.resolvedPuzzle())
        XCTAssertTrue(level.usesCalibratedRecipe)
    }

    func testHistoryKeepsVersionedRootAndActualContiguousCompletion() {
        var history = ExpeditionCosmosHistory(calibrated:true)
        XCTAssertEqual(history.current,.calibratedCuratedV4)
        let date = Date(timeIntervalSince1970:1798416000)
        let all: (String) -> Set<Int> = { _ in Set(0..<5000) }
        let first = history.advanceJourneyIfEligible(now:date,solved:all)
        XCTAssertEqual(first,.journeyV4(started:1798416000,galaxy:0))
        let second = history.advanceJourneyIfEligible(now:date,solved:all)
        XCTAssertEqual(second,.journeyV4(started:1798416000,galaxy:1))
        XCTAssertEqual(history.initial,.calibratedCuratedV4)
    }
}
