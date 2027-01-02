import XCTest
import Foundation
@testable import PuzzallKit

final class WatchQualifiedPracticeTests: XCTestCase {
    func testWatchRegistryEqualsReleasedProductCatalogue() {
        XCTAssertEqual(Set(WatchQualifiedPractice.families.map(\.kind)),Set(PuzzleKind.releasedKindsV1))
        for type in WatchQualifiedPractice.families {
            XCTAssertEqual(WatchQualifiedPractice.levels(for:type),CalibratedPuzzleGenerator.availableDifficulties(for:type.kind))
        }
    }

    func testFullWatchCatalogueAndActualReplayUseOneSharedEngine() throws {
        let families=WatchQualifiedPractice.families
        XCTAssertEqual(families.count,23)
        XCTAssertEqual(families.reduce(0){$0+WatchQualifiedPractice.levels(for:$1).count},72)
        for family in families {
            let bands=WatchQualifiedPractice.levels(for:family)
            XCTAssertEqual(bands,CalibratedPuzzleGenerator.availableDifficulties(for:family.kind))
            let level=try XCTUnwrap(bands.first)
            var game=try XCTUnwrap([UInt64(20270102),12648430,1].lazy.compactMap{
                WatchQualifiedPractice.generate(family,band:level,seed:$0)
            }.first, family.rawValue)
            let initial=game
            XCTAssertTrue(WatchQualifiedPractice.valid(game,type:family),family.rawValue)
            if family.kind.isMoveBased {
                XCTAssertTrue(game.make(try XCTUnwrap(game.legalMoves.first)))
            } else if family == .maze {
                let path=MazePath.solution(in:game.puzzle)
                XCTAssertTrue(game.drawMaze(Array(path.prefix(2))))
            } else if family == .shape {
                let n=game.puzzle.size
                let cells=game.puzzle.solution.indices.filter{game.puzzle.solution[$0]==1}
                let r=try XCTUnwrap(cells.map{$0/n}.min()),c=try XCTUnwrap(cells.map{$0%n}.min())
                let shape=cells.map{GridPoint($0/n-r,$0%n-c)}.sorted()
                XCTAssertTrue(TinyShapeFit.place(piece:1,shape:shape,anchor:r*n+c,session:&game))
            } else {
                let cell=try XCTUnwrap(game.entries.indices.first { !game.isGiven($0) })
                let value=try XCTUnwrap(WatchQualifiedPractice.symbols(for:game).compactMap{$0}.first)
                XCTAssertTrue(WatchQualifiedPractice.set(value,at:cell,type:family,session:&game))
            }
            let roundtrip=try JSONDecoder().decode(GameSession.self,from:JSONEncoder().encode(game))
            XCTAssertEqual(roundtrip,game)
            XCTAssertTrue(WatchQualifiedPractice.valid(roundtrip,type:family),family.rawValue)
            if !game.completed {
                XCTAssertNotNil(game.undo())
                XCTAssertEqual(game.entries,initial.entries)
            }
            let solved=GameSession.finished(initial.puzzle)
            XCTAssertTrue(solved.completed)
            XCTAssertTrue(WatchQualifiedPractice.valid(solved,type:family))
            XCTAssertFalse(WatchQualifiedPractice.valid(GameSession(puzzle:family.generate(seed:42)),type:family))
        }
    }

    func testLargeCalibratedBoardsUseActualSymbolsAndGeometry() throws {
        let sudoku=try XCTUnwrap(WatchQualifiedPractice.generate(.sudoku,band:.medium,seed:20270102))
        XCTAssertEqual(sudoku.puzzle.size,9)
        XCTAssertEqual(WatchQualifiedPractice.symbols(for:sudoku),[nil]+(1...9).map(Optional.some))
        let knight=try XCTUnwrap(WatchQualifiedPractice.generate(.knight,band:.hard,seed:12648430))
        XCTAssertEqual(knight.puzzle.size,6)
        XCTAssertEqual(WatchQualifiedPractice.symbols(for:knight).count,37)
        let nonogram=try XCTUnwrap([UInt64(12648430),20270102].lazy.compactMap{
            WatchQualifiedPractice.generate(.nonogram,band:.expert,seed:$0)
        }.first)
        XCTAssertEqual(nonogram.puzzle.size,12)
        XCTAssertEqual(WatchQualifiedPractice.symbols(for:nonogram),[nil,1,0])
        let maze=try XCTUnwrap(WatchQualifiedPractice.generate(.maze,band:.easy,seed:12648430))
        XCTAssertEqual(maze.puzzle.size,16)
        XCTAssertTrue(WatchQualifiedPractice.valid(maze,type:.maze))
        let shape=try XCTUnwrap(WatchQualifiedPractice.generate(.shape,band:.medium,seed:12648430))
        XCTAssertEqual(shape.puzzle.size,6)
        XCTAssertTrue(TinyShapeFit.validBoard(shape))
        XCTAssertTrue(WatchQualifiedPractice.valid(shape,type:.shape))
        XCTAssertNil(WatchQualifiedPractice.generate(.binary,band:.easy,seed:1))
    }
}
