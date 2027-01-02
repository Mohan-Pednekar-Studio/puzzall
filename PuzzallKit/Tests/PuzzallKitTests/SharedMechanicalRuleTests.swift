import Foundation
import XCTest
@testable import PuzzallKit
import PuzzleMechanics

final class SharedMechanicalRuleTests:XCTestCase {
    func testActualSharedRuleAndMoveAdaptersPreserveAllSharedFamilyGeometry()throws{
        let kinds=PuzzallKit.PuzzleKind.internalSoloKindsV1
        let enc=JSONEncoder();enc.outputFormatting = [.sortedKeys]
        for kind in kinds {
            let band=try XCTUnwrap(PuzzallKit.CalibratedPuzzleGenerator.availableDifficulties(for:kind).first)
            let p=try XCTUnwrap(PuzzallKit.CalibratedPuzzleGenerator.generate(kind:kind,difficulty:band,seed:20270102))
            let neutral=try XCTUnwrap(SharedGeneration.neutralBoard(p))
            XCTAssertEqual(try enc.encode(p),try enc.encode(neutral),kind.rawValue)
            XCTAssertEqual(PuzzallKit.Rules.groups(of:p),PuzzleMechanics.Rules.groups(of:neutral))
            XCTAssertEqual(PuzzallKit.PuzzleValidator.validate(p).isValid,PuzzleMechanics.PuzzleValidator.validate(neutral).isValid)
            let entries=p.startEntries
            XCTAssertEqual(PuzzallKit.Rules.conflicts(in:p,entries:entries),PuzzleMechanics.Rules.conflicts(in:neutral,entries:entries))
            XCTAssertEqual(PuzzallKit.Rules.completedGroups(in:p,entries:entries),PuzzleMechanics.Rules.completedGroups(in:neutral,entries:entries))
            XCTAssertEqual(PuzzallKit.Rules.litCells(in:p,entries:entries),PuzzleMechanics.Rules.litCells(in:neutral,entries:entries))
            let moves=PuzzallKit.MoveRules.legalMoves(in:p,entries:entries)
            let sharedMoves=PuzzleMechanics.MoveRules.legalMoves(in:neutral,entries:entries)
            XCTAssertEqual(try enc.encode(moves),try enc.encode(sharedMoves))
            XCTAssertEqual(PuzzallKit.MoveRules.moveLimit(of:p),PuzzleMechanics.MoveRules.moveLimit(of:neutral))
            if let m=moves.first,let shared=sharedMoves.first {
                XCTAssertEqual(PuzzallKit.MoveRules.result(of:m,in:p,entries:entries),PuzzleMechanics.MoveRules.result(of:shared,in:neutral,entries:entries))
                XCTAssertEqual(try enc.encode(PuzzallKit.MoveRules.nextMove(in:p,entries:entries,movesMade:0)),
                               try enc.encode(PuzzleMechanics.MoveRules.nextMove(in:neutral,entries:entries,movesMade:0)))
            }
        }
        let mine=PuzzallKit.PuzzleGenerator.generate(kind:.mineLogic,difficulty:.beginner,seed:1)
        let neutralMine=try XCTUnwrap(SharedGeneration.neutralBoard(mine))
        XCTAssertEqual(try enc.encode(mine),try enc.encode(neutralMine))
    }
    func testInvalidHistoricalCertificateIsPreservedAndRejectedByNeutralValidator()throws{
        let p=try XCTUnwrap(PuzzallKit.CalibratedPuzzleGenerator.generate(kind:.sudoku,difficulty:.beginner,seed:20270102))
        var raw=try XCTUnwrap(JSONSerialization.jsonObject(with:JSONEncoder().encode(p)) as? [String:Any])
        var recipe=try XCTUnwrap(raw["calibratedRecipe"] as? [String:Any])
        recipe["version"]=99;raw["calibratedRecipe"]=recipe
        let invalid=try JSONDecoder().decode(PuzzallKit.Puzzle.self,from:JSONSerialization.data(withJSONObject:raw))
        let shared=try XCTUnwrap(SharedGeneration.neutralBoard(invalid))
        XCTAssertEqual(shared.calibratedRecipe?.version,99)
        XCTAssertEqual(PuzzallKit.PuzzleValidator.validate(invalid).issues,[.malformed("calibration version")])
        XCTAssertFalse(PuzzleMechanics.PuzzleValidator.validate(shared).isValid)
    }
}
