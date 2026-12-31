import XCTest
@testable import PuzzleCore

final class MineLogicTests: XCTestCase {
    func testEveryBandIsForcedUniqueAndDeterministic() {
        for difficulty in Difficulty.allCases {
            for seed in UInt64(1)...6 {
                let p = MineLogic.generate(difficulty: difficulty, seed: seed)
                XCTAssertEqual(p, MineLogic.generate(difficulty: difficulty, seed: seed))
                XCTAssertEqual(p.size, MineLogic.size(for: difficulty))
                XCTAssertTrue(MineLogic.solves(MineLogic.board(p), depth: MineLogic.depth(for: difficulty)), "\(difficulty) \(seed)")
                XCTAssertEqual(MineLogic.countSolutions(MineLogic.board(p)), 1, "\(difficulty) \(seed)")
                XCTAssertTrue(MineLogic.isValidSolution(n: p.size, p.solution, layout: p.layout ?? []))
                XCTAssertTrue(PuzzleValidator.validate(p).isValid, "\(difficulty) \(seed)")
            }
        }
    }

    func testDeeperBandsNeedMoreThanSingleNumbers() {
        for seed in UInt64(1)...6 {
            let p = MineLogic.generate(difficulty: .medium, seed: seed)
            XCTAssertFalse(MineLogic.solves(MineLogic.board(p), depth: .single), "\(seed)")
        }
    }

    func testMarkingTheMinesCompletesAndHintsLeadThere() {
        let p = MineLogic.generate(difficulty: .beginner, seed: 3)
        var session = GameSession(puzzle: p)
        XCTAssertNotNil(session.nextHint)
        for cell in p.solution.indices where p.solution[cell] == 1 {
            session.cycle(cell, order: [nil, 1, 0])
        }
        XCTAssertTrue(session.completed)
        XCTAssertTrue(MineLogic.conflicts(in: p, entries: session.entries).isEmpty)
    }

    func testMineLogicStaysOutOfReleasedPools() {
        XCTAssertFalse(PuzzleKind.releasedKindsV1.contains(.mineLogic))
        XCTAssertTrue(PuzzleKind.internalSoloKindsV1.contains(.mineLogic))
    }
}
