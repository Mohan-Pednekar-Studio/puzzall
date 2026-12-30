import XCTest
@testable import PuzzleCore

final class LocalSoloProgressTests: XCTestCase {
    func testAcceptedActionsAndExactReplayDoNotShareOtherNamespaces() throws {
        let namespace = "test.local.solo.v1"
        var progress = try LocalSoloProgress(namespace: namespace)
        try progress.start(kind: .towerOfHanoi, difficulty: .easy, seed: 741)
        let original = try XCTUnwrap(progress.session)
        let action = CanonicalBoardAction.move(try XCTUnwrap(original.legalMoves.first))
        try progress.apply(action)
        XCTAssertNotEqual(progress.session?.entries, original.entries)
        let restored = try LocalSoloProgress.restore(progress.encoded(), namespace: namespace)
        XCTAssertEqual(restored.session, progress.session)
        XCTAssertEqual(restored.solved, 0)
        XCTAssertThrowsError(try LocalSoloProgress.restore(progress.encoded(), namespace: "different.solo.v1"))
        let before = progress.session
        XCTAssertThrowsError(try progress.apply(.hint))
        XCTAssertEqual(progress.session, before)
        try progress.apply(.undo)
        XCTAssertEqual(progress.session?.entries, original.entries)
        try progress.restart()
        XCTAssertEqual(progress.session, original)
    }
    func testGenuineSolveCountsOnceAndRestoresPreviousWebSchema() throws {
        let namespace = "puzzall.web.solo.v1"
        let p = try XCTUnwrap(CalibratedPuzzleGenerator.generate(kind: .towerOfHanoi, difficulty: .easy, seed: 741))
        let bytes = Data("{\"format\":\"puzzall.web.solo.v1\",\"solved\":0,\"recipe\":{\"kind\":\"towerOfHanoi\",\"difficulty\":\"easy\",\"seed\":\"\(p.seed)\"},\"actions\":[]}".utf8)
        var progress = try LocalSoloProgress.restore(bytes, namespace: namespace)
        let original = try XCTUnwrap(progress.session)
        let moves = try XCTUnwrap(TowerOfHanoi.solve(original.puzzle, entries: original.entries, budget: TowerOfHanoi.limit(original.puzzle)))
        XCTAssertFalse(moves.isEmpty)
        for move in moves { try progress.apply(.move(move)) }
        XCTAssertEqual(progress.session?.completed, true)
        XCTAssertEqual(progress.solved, 1)
        let restored = try LocalSoloProgress.restore(progress.encoded(), namespace: namespace)
        XCTAssertEqual(restored.session, progress.session)
        XCTAssertEqual(restored.solved, 1)
        XCTAssertThrowsError(try progress.restart())
        XCTAssertThrowsError(try progress.apply(.undo))
        XCTAssertEqual(progress.solved, 1)
        try progress.start(kind: .towerOfHanoi, difficulty: .easy, seed: 741)
        XCTAssertEqual(progress.solved, 1)
        XCTAssertEqual(progress.session?.completed, false)
    }
    func testUnsupportedInternalAndCorruptSaveRejectWithoutMutation() throws {
        var progress = try LocalSoloProgress(namespace: "test.solo.v1")
        let original = progress.session
        XCTAssertThrowsError(try progress.start(kind: .slidingTiles, difficulty: .beginner, seed: 1))
        XCTAssertThrowsError(try progress.start(kind: .maze, difficulty: .expert, seed: 1))
        XCTAssertEqual(progress.session, original)
        XCTAssertThrowsError(try LocalSoloProgress.restore(Data("{\"format\":\"other\"}".utf8), namespace: "test.solo.v1"))
    }
}
