import XCTest
import Foundation
@testable import PuzzallKit

final class LocalPreviewCatalogueTests:XCTestCase {
    func testPreviewIsExplicitAndCannotRestoreIntoReleasedPractice() throws {
        let namespace="puzzall.windowed.internal-practice.v1"
        XCTAssertThrowsError(try LocalSoloProgress(namespace:namespace))
        XCTAssertThrowsError(try LocalSoloProgress(namespace:"puzzall.windowed.practice.v1",profile:.internalPractice))
        var publicPractice=try LocalSoloProgress(namespace:"puzzall.native.solo.v1")
        var internalPractice=try LocalSoloProgress(namespace:namespace,profile:.internalPractice)
        XCTAssertEqual(internalPractice.profile.kinds,PuzzleKind.internalSoloKindsV1)
        for kind:PuzzleKind in [.mineLogic,.slidingTiles] {
            for band in CalibratedPuzzleGenerator.availableDifficulties(for:kind) {
                XCTAssertThrowsError(try publicPractice.start(kind:kind,difficulty:band,seed:12648430))
                try internalPractice.start(kind:kind,difficulty:band,seed:12648430)
                let game=try XCTUnwrap(internalPractice.session)
                let action:CanonicalBoardAction
                if kind.isMoveBased {action = .move(try XCTUnwrap(game.legalMoves.first))}
                else {action = .set(cell:try XCTUnwrap(game.entries.firstIndex(where:{$0==nil})),value:1)}
                try internalPractice.apply(action)
                let bytes=try internalPractice.encoded()
                XCTAssertThrowsError(try LocalSoloProgress.restore(bytes,namespace:namespace))
                XCTAssertThrowsError(try LocalSoloProgress.restore(bytes,namespace:"puzzall.native.solo.v1"))
                let restored=try LocalSoloProgress.restore(bytes,namespace:namespace,profile:.internalPractice)
                XCTAssertEqual(restored.session?.entries,internalPractice.session?.entries)
            }
        }
    }

    func testWatchPreviewFullBoardRequiresInternalAdmission() throws {
        XCTAssertEqual(Set(TinyPuzzle.legacyCases.map(\.kind)),Set(PuzzleKind.releasedKindsV1))
        XCTAssertEqual(Set(WatchQualifiedPractice.families(internalPreview:true).map(\.kind)),Set(PuzzleKind.internalSoloKindsV1))
        for type:TinyPuzzle in [.sliding,.mine] {
            XCTAssertTrue(WatchQualifiedPractice.levels(for:type).isEmpty)
            for band in WatchQualifiedPractice.levels(for:type,internalPreview:true) {
                XCTAssertNil(WatchQualifiedPractice.generate(type,band:band,seed:12648430))
                var game=try XCTUnwrap(WatchQualifiedPractice.generate(type,band:band,seed:12648430,internalPreview:true))
                XCTAssertFalse(WatchQualifiedPractice.valid(game,type:type))
                if type == .sliding { XCTAssertTrue(game.make(try XCTUnwrap(game.legalMoves.first))) }
                else {
                    let index=try XCTUnwrap(game.entries.firstIndex(where:{$0==nil}))
                    XCTAssertFalse(WatchQualifiedPractice.set(1,at:index,type:type,session:&game))
                    XCTAssertTrue(WatchQualifiedPractice.set(1,at:index,type:type,session:&game,internalPreview:true))
                }
                let restored=try JSONDecoder().decode(GameSession.self,from:JSONEncoder().encode(game))
                XCTAssertTrue(WatchQualifiedPractice.valid(restored,type:type,internalPreview:true))
                XCTAssertFalse(WatchQualifiedPractice.valid(restored,type:type))
                if !game.completed{XCTAssertNotNil(game.undo())}
            }
        }
    }
}
