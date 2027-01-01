import Foundation
import XCTest
@testable import PuzzallKit
import PuzzleMechanics

final class SharedGenerationMigrationTests: XCTestCase {
    func testAllReleasedFamiliesUseSharedQualifiedBands() {
        for local in PuzzallKit.PuzzleKind.releasedKindsV1 {
            guard let shared = SharedGeneration.kind(local) else {
                XCTFail("Released family lacks shared engine: \(local.rawValue)")
                continue
            }
            XCTAssertEqual(PuzzallKit.CalibratedPuzzleGenerator.availableDifficulties(for: local).map(\.rawValue),
                           PuzzleMechanics.CalibratedPuzzleGenerator.availableDifficulties(for: shared).map(\.rawValue))
        }
        XCTAssertNil(SharedGeneration.kind(.mineLogic))
        XCTAssertNotNil(SharedGeneration.kind(.slidingTiles))
    }

    func testSharedRecipeAndReplayPreserveLocalModelForEveryReleasedFamily() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let seed: UInt64 = 20270102
        for local in PuzzallKit.PuzzleKind.releasedKindsV1 {
            let shared = try XCTUnwrap(SharedGeneration.kind(local))
            let band = try XCTUnwrap(PuzzallKit.CalibratedPuzzleGenerator.availableDifficulties(for: local).first)
            let ordinary = PuzzallKit.PuzzleGenerator.generate(kind: local, difficulty: band, seed: seed)
            let neutralOrdinary = PuzzleMechanics.PuzzleGenerator.generate(kind: shared, difficulty: SharedGeneration.band(band), seed: seed)
            XCTAssertEqual(try encoder.encode(ordinary), try encoder.encode(neutralOrdinary), local.rawValue)
            let current = PuzzallKit.CalibratedPuzzleGenerator.generate(kind: local, difficulty: band, seed: seed)
            let expected = PuzzleMechanics.CalibratedPuzzleGenerator.generate(kind: shared, difficulty: SharedGeneration.band(band), seed: seed)
            XCTAssertEqual(try encoder.encode(current), try encoder.encode(expected), local.rawValue)
            if let current {
                XCTAssertEqual(PuzzallKit.CalibratedPuzzleGenerator.replay(kind: local, difficulty: band, seed: current.seed), current)
                XCTAssertEqual(try JSONDecoder().decode(PuzzallKit.Puzzle.self, from: encoder.encode(current)), current)
            }
        }
    }
}
