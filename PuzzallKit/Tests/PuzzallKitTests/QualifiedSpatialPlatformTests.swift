import XCTest
import Foundation
@testable import PuzzallKit

final class QualifiedSpatialPlatformTests:XCTestCase {
    func testAllSpatialBandsUseTheSameAtomicEditsAndRestore() throws {
        var witnessed=0
        for type:TinyPuzzle in [.map,.shape,.maze] {
            for band in WatchQualifiedPractice.levels(for:type) {
                let game=try XCTUnwrap(WatchQualifiedPractice.generate(type,band:band,seed:12648430))
                var edited=game
                let p=game.puzzle
                switch type {
                case .map:
                    let i=try XCTUnwrap(p.givens.firstIndex(where:{$0==nil}))
                    XCTAssertTrue(edited.setRegion(of:i,to:1))
                    XCTAssertTrue(edited.entries.indices.filter{p.regions[$0]==p.regions[i]}.allSatisfy{edited.entries[$0]==1})
                case .shape:
                    let base=TinyShapeFit.baseShape(piece:1,puzzle:p)
                    let orientation=TinyShapeFit.legalAnchors(piece:1,shape:base,session:edited).isEmpty ? TinyShapeFit.rotate(base):base
                    let anchor=try XCTUnwrap(TinyShapeFit.legalAnchors(piece:1,shape:orientation,session:edited).sorted().first)
                    XCTAssertTrue(TinyShapeFit.place(piece:1,shape:orientation,anchor:anchor,session:&edited))
                case .maze:
                    let neighbour=try XCTUnwrap(MazePath.neighbors(of:0,in:p).first)
                    XCTAssertTrue(edited.drawMaze([0,neighbour]))
                default: XCTFail("Not a spatial route")
                }
                let restored=try JSONDecoder().decode(GameSession.self,from:JSONEncoder().encode(edited))
                XCTAssertTrue(WatchQualifiedPractice.valid(restored,type:type))
                XCTAssertEqual(restored.entries,edited.entries)
                XCTAssertNotNil(edited.undo())
                XCTAssertEqual(edited.entries,game.entries)
                XCTAssertEqual(edited.mazeEdges,game.mazeEdges)
                witnessed+=1
            }
        }
        XCTAssertEqual(witnessed,6)
    }
}
