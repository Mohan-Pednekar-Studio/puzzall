import XCTest
import Foundation
import PuzzleMechanics
@testable import PuzzallKit

final class NeutralCalibrationParityTests:XCTestCase {
    func testEveryQualifiedFamilyBandHasExactSharedProofEvidence() throws {
        let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
        var count=0
        for kind in PuzzallKit.PuzzleKind.internalSoloKindsV1 {
            for band in PuzzallKit.CalibratedPuzzleGenerator.availableDifficulties(for:kind) {
                let seed:UInt64=20270102
                let board=try XCTUnwrap(PuzzallKit.CalibratedPuzzleGenerator.prepare(kind:kind,difficulty:band,seed:seed)
                    ?? PuzzallKit.CalibratedPuzzleGenerator.prepare(kind:kind,difficulty:band,seed:42), "\(kind)/\(band)")
                let neutral=try XCTUnwrap(SharedGeneration.neutralBoard(board))
                for budget in [0,500,PuzzallKit.LogicalDifficultyCalibration.maxOperations] {
                    let old=PuzzallKit.LogicalDifficultyCalibration.assess(board,operationLimit:budget)
                    let shared=PuzzleMechanics.LogicalDifficultyCalibration.boundedAssess(neutral,operationLimit:budget)
                    XCTAssertEqual(try encoder.encode(old),try encoder.encode(shared),"\(kind)/\(band)/\(budget)")
                }
                count+=1
            }
        }
        XCTAssertEqual(count,76)
    }
    func testPegResourceProofConsumerUsesTheNeutralEvidence()throws {
        // The exact potential invariant has its original test in PuzzleCore.
        // The product's view of that proof must also remain byte-identical.
        let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
        for tier:PuzzallKit.Difficulty in [.beginner,.medium,.expert] {
            let puzzle=PuzzallKit.PuzzleGenerator.generate(kind:.pegSolitaire,difficulty:tier,seed:6381)
            let neutral=try XCTUnwrap(SharedGeneration.neutralBoard(puzzle))
            let local=PuzzallKit.LogicalDifficultyCalibration.assess(puzzle)
            let shared=PuzzleMechanics.LogicalDifficultyCalibration.assess(neutral)
            XCTAssertEqual(try encoder.encode(local),try encoder.encode(shared))
            XCTAssertNotEqual(local.status,.invalidBoard)
        }
    }
    func testExtendedProofEvidenceMatchesForActualOrdinaryAndExclusiveBoards()throws {
        let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
        let exclusive=try XCTUnwrap(PuzzallKit.CalibratedSingularGenerator.replay(kind:.nonogram,seed:6912753994810588361))
        XCTAssertEqual(PuzzallKit.LogicalDifficultyCalibration.assessSingular(exclusive).status,.certified)
        var boards=[exclusive]
        for kind:PuzzallKit.PuzzleKind in [.nonogram,.towerOfHanoi,.mineLogic,.takuzu] {
            boards.append(PuzzallKit.PuzzleGenerator.generate(kind:kind,difficulty:.beginner,seed:42))
        }
        for board in boards {
            let kind=board.kind
            let neutral=try XCTUnwrap(SharedGeneration.neutralBoard(board))
            for limit in [0,500,300_000] {
                let product=PuzzallKit.LogicalDifficultyCalibration.assessSingular(board,operationLimit:limit)
                let shared=PuzzleMechanics.LogicalDifficultyCalibration.boundedAssessSingular(neutral,operationLimit:limit)
                XCTAssertEqual(try encoder.encode(product),try encoder.encode(shared),"\(kind)/\(limit)")
            }
        }
    }
}
