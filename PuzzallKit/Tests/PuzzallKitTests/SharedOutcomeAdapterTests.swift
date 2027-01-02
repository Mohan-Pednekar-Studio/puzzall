import Foundation
import XCTest
@testable import PuzzallKit
import PuzzleMechanics

final class SharedOutcomeAdapterTests:XCTestCase {
    func testActualAppSessionsRetainMechanicalCompletionAcrossFamilies() throws {
        for kind in PuzzallKit.PuzzleKind.releasedKindsV1+[.slidingTiles] {
            let band=try XCTUnwrap(PuzzallKit.CalibratedPuzzleGenerator.availableDifficulties(for:kind).first)
            let puzzle=try XCTUnwrap(PuzzallKit.CalibratedPuzzleGenerator.generate(kind:kind,difficulty:band,seed:20270102))
            let initial=GameSession(puzzle:puzzle)
            let neutral=try XCTUnwrap(SharedGeneration.neutralBoard(puzzle))
            XCTAssertEqual(initial.completed,BoardOutcome.isComplete(in:neutral,entries:initial.entries,mazeEdges:[],movesMade:0))
            for cell in initial.entries.indices {
                XCTAssertEqual(initial.cellIsCorrect(cell),BoardOutcome.cellMatches(in:neutral,entries:initial.entries,cell:cell),kind.rawValue)
            }
            XCTAssertFalse(initial.cellIsCorrect(-1))
            let solved=GameSession.finished(puzzle)
            XCTAssertTrue(solved.completed,kind.rawValue)
            if kind == .maze { XCTAssertTrue(solved.hasValidMazeState) }
            let edges=Set(solved.mazeEdges.map { PuzzleMechanics.MazeEdge($0.from,$0.to) })
            XCTAssertTrue(BoardOutcome.isComplete(in:neutral,entries:solved.entries,mazeEdges:edges,movesMade:solved.movesMade))
            let encoded=try JSONEncoder().encode(solved)
            XCTAssertEqual(try JSONDecoder().decode(GameSession.self,from:encoded),solved)
        }
    }
}
