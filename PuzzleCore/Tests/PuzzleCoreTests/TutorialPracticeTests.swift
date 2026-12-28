import XCTest
@testable import PuzzleCore

final class TutorialPracticeTests: XCTestCase {
    func testPracticeUsesGeneratedSessionAndSeparateFreeHelp() throws {
        let puzzle = PuzzleGenerator.generate(kind: .latinSquare, difficulty: .beginner, seed: 260)
        let real = GameSession(puzzle: puzzle)
        var lesson = TutorialPractice(puzzle: puzzle)
        XCTAssertEqual(lesson.session, real)
        XCTAssertEqual(lesson.freePhotons, 2)
        XCTAssertTrue(lesson.apply(.hint))
        XCTAssertEqual(lesson.freePhotons, 1)
        XCTAssertFalse(lesson.apply(.hint))
        XCTAssertFalse(lesson.hintCells.isEmpty)
        XCTAssertTrue(lesson.apply(.deepenHint))
        XCTAssertEqual(lesson.freePhotons, 1)
        XCTAssertTrue(lesson.apply(.check))
        XCTAssertEqual(lesson.freePhotons, 0)
        XCTAssertFalse(lesson.apply(.check))
        XCTAssertFalse(lesson.isComplete)
        let cell = try XCTUnwrap(puzzle.givens.firstIndex(where: { $0 == nil }))
        XCTAssertTrue(lesson.apply(.set(cell: cell, value: puzzle.solution[cell])))
        XCTAssertTrue(lesson.isComplete)
        XCTAssertFalse(lesson.apply(.hint))
        XCTAssertEqual(real.entries, GameSession(puzzle: puzzle).entries)
        XCTAssertEqual(real.hintsUsed, 0)
        XCTAssertEqual(real.checksUsed, 0)
        XCTAssertNil(lesson.session.leagueAttempt)
        XCTAssertEqual(lesson.session.elapsed, 0)
        XCTAssertEqual(TutorialPractice(puzzle: puzzle).freePhotons, 2)
    }

    func testCoreRefillPreservesBothVaultsAndRetainedBalance() {
        let date = Date(timeIntervalSince1970: 260)
        for plan in [TokenPlan.standard, .infinity] {
            let bank = TokenBank(stored: 1, since: date, plan: plan, purchased: 15, earned: 8, leagueBonus: 3)
            let full = bank.refilledForInitialTutorial(at: date)
            XCTAssertEqual(full.stored, full.capacity)
            XCTAssertEqual(full.purchased, 15)
            XCTAssertEqual(full.earned, 8)
            XCTAssertEqual(full.plan, plan)
            XCTAssertEqual(full.leagueBonus, 3)
            XCTAssertEqual(full.refilledForInitialTutorial(at: date), full)
        }
        let retained = TokenBank(stored: 30, since: date, plan: .standard, purchased: 15, earned: 8)
        XCTAssertEqual(retained.refilledForInitialTutorial(at: date), retained)
    }
}
