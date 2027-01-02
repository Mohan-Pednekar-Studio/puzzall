import XCTest
import Foundation
@testable import PuzzallKit

final class QualifiedMovePlatformTests: XCTestCase {
    func testAllReleasedMoveBandsUseAcceptedSharedReplayAndExactUndo() throws {
        let types:[TinyPuzzle] = [.peg,.sowing,.storehouse,.hanoi,.jugs]
        var witnessed=0
        for type in types {
            for band in CalibratedPuzzleGenerator.availableDifficulties(for:type.kind) {
                let p=try XCTUnwrap([UInt64(12648430),42,1].lazy.compactMap {
                    CalibratedPuzzleGenerator.generate(kind:type.kind,difficulty:band,seed:$0)
                }.first)
                var game=GameSession(puzzle:p)
                XCTAssertTrue(WatchQualifiedPractice.valid(game,type:type))
                let initial=game.entries
                XCTAssertTrue(game.make(try XCTUnwrap(game.legalMoves.first)))
                let restored=try JSONDecoder().decode(GameSession.self,from:JSONEncoder().encode(game))
                XCTAssertEqual(game.entries,restored.entries)
                XCTAssertTrue(WatchQualifiedPractice.valid(restored,type:type))
                if !game.completed {
                    XCTAssertNotNil(game.undo());XCTAssertEqual(game.entries,initial)
                }
                witnessed+=1
            }
        }
        XCTAssertEqual(witnessed,11)
    }
}
