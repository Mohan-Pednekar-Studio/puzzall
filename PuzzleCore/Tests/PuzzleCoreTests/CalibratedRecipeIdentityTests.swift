import Foundation
import XCTest
@testable import PuzzleCore

final class CalibratedRecipeIdentityTests: XCTestCase {
    func testVersionedDifficultyPreservesActualSlidingMoveLimitAndOldIdentity() throws {
        // A real procedural seed from the independent 1,200-board sample.
        let seed: UInt64 = 5025205164770696839
        let raw = PuzzleGenerator.generate(kind: .slidingTiles, difficulty: .easy, seed: seed)
        let found = try XCTUnwrap(CertifiedCandidateSearch.search(kind: .slidingTiles, requested: .beginner,
                                                                 seed: seed, maximumCandidates: 1) { candidate in
            PuzzleGenerator.generate(kind: .slidingTiles, difficulty: .easy, seed: candidate)
        })
        let calibrated = try XCTUnwrap(found.materialized(source: .legacy))
        XCTAssertEqual(calibrated.difficulty, .beginner)
        XCTAssertEqual(calibrated.givens, raw.givens)
        XCTAssertEqual(calibrated.solution, raw.solution)
        XCTAssertEqual(calibrated.startEntries, raw.startEntries)
        XCTAssertEqual(calibrated.moveLimit, raw.moveLimit)
        XCTAssertNotEqual(calibrated.id, raw.id)
        XCTAssertEqual(raw.id, "slidingTiles-easy-\(raw.seed)")
        XCTAssertTrue(calibrated.id.hasPrefix("v2-slidingTiles-beginner-"))
        XCTAssertTrue(PuzzleValidator.validate(calibrated).isValid)
        let data = try JSONEncoder().encode(calibrated)
        XCTAssertEqual(try JSONDecoder().decode(Puzzle.self, from: data), calibrated)
        let legacyData = try JSONEncoder().encode(raw)
        XCTAssertFalse(String(decoding: legacyData, as: UTF8.self).contains("calibratedRecipe"))
        XCTAssertEqual(try JSONDecoder().decode(Puzzle.self, from: legacyData), raw)
        // A V2 seed cannot be silently sent to a V1 friend.
        XCTAssertNil(SharedPuzzle(sharing: calibrated))
    }

    func testForgedHigherBandFailsIndependentValidation() throws {
        let source: UInt64 = 712
        let found = try XCTUnwrap(CertifiedCandidateSearch.search(kind: .towerOfHanoi, requested: .easy, seed: source) {
            PuzzleGenerator.generate(kind: .towerOfHanoi, difficulty: .expert, seed: $0)
        })
        let good = try XCTUnwrap(found.materialized(source: .legacy))
        XCTAssertTrue(PuzzleValidator.validate(good).isValid)
        let forged = Puzzle(kind: good.kind, difficulty: .expert, seed: good.seed,
                            size: good.size, givens: good.givens, solution: good.solution,
                            layout: good.layout, calibratedRecipe: good.calibratedRecipe)
        XCTAssertFalse(PuzzleValidator.validate(forged).isValid)
    }
}
