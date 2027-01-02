import XCTest
@testable import PuzzallKit

final class SoloLevelsTests: XCTestCase {
    func testEveryUncertifiedLevelIsPlayableAndMarkedAsUncertified() throws {
        for kind in PuzzleKind.releasedKindsV1 {
            for difficulty in Difficulty.allCases where !CalibratedPuzzleGenerator.supports(difficulty, for: kind) {
                let board = try XCTUnwrap(SoloLevels.generate(kind: kind, difficulty: difficulty, seed: 41))
                XCTAssertEqual(board.difficulty, difficulty, "\(kind) \(difficulty)")
                XCTAssertNil(board.calibratedRecipe, "\(kind) \(difficulty)")
                XCTAssertTrue(PuzzleValidator.validate(board).isValid, "\(kind) \(difficulty)")
            }
        }
    }

    func testCertifiedLevelsStillUseTheCertifiedRecipe() throws {
        let board = try XCTUnwrap(SoloLevels.generate(kind: .latinSquare, difficulty: .beginner, seed: 41))
        XCTAssertNotNil(board.calibratedRecipe)
    }

    func testFriendsCanPlayAnExtraFreeLevel() throws {
        let board = try XCTUnwrap(SoloLevels.generate(kind: .latinSquare, difficulty: .medium, seed: 41))
        XCTAssertEqual(SharedPuzzle(sharing: board)?.puzzle(), board)
    }

    func testExtraLevelsNeverTakeAwayCertifiedAccess() {
        // Shape Fit is certified from Solar: still open at once, although Lunar now exists.
        XCTAssertNil(SoloLevels.prerequisite(kind: .shapeFit, difficulty: .easy, mastered: []))
        // Binary Puzzle skips a certified Solar: Lunar still opens Stellar.
        XCTAssertNil(SoloLevels.prerequisite(kind: .takuzu, difficulty: .medium, mastered: [.beginner]))
        XCTAssertEqual(SoloLevels.prerequisite(kind: .takuzu, difficulty: .easy, mastered: []), .beginner)
        XCTAssertEqual(SoloLevels.prerequisite(kind: .latinSquare, difficulty: .medium, mastered: [.beginner]), .easy)
        XCTAssertNil(SoloLevels.prerequisite(kind: .latinSquare, difficulty: .medium, mastered: [.easy]))
    }

    /// League selection only ever names certified pairs, so no extra solo level can reach it.
    func testCertifiedLeagueNeverSelectsAnExtraLevel() throws {
        var week = LeagueWeek(containing: DayKey(year: 2027, month: 1, day: 4))
        for _ in 0..<12 {
            for league in League.allCases {
                for slot in try XCTUnwrap(WeeklyLeaguePolicyV5.announced(week: week, league: league)) {
                    let difficulty = try XCTUnwrap(slot.tier.difficulty)
                    XCTAssertTrue(CalibratedPuzzleGenerator.supports(difficulty, for: slot.family),
                                  "\(league) \(slot.family) \(difficulty)")
                }
            }
            week = week.next
        }
    }

    /// The current weekly league's boards and score reference are untouched by solo levels.
    func testWeeklyLeagueBoardsAndReferencesArePinned() throws {
        let week = LeagueWeek(containing: DayKey(year: 2027, month: 1, day: 4))
        let entry = WeeklyLeagueEntry(playerKey: 22)
        var pins: [String] = []
        for league in [League.asteroid, .singularity] {
            let ledger = WeeklyLeagueLedger(week: week, league: league, playerKey: 22, ranked: false)
            let slot = try XCTUnwrap(ledger.announced.first)
            let board = try XCTUnwrap(ledger.preview(slot, at: Double(week.monday.dayNumber) * 86_400 + 1, entry: entry))
            pins.append("\(board.puzzle.id) \(WeeklyLeagueLedger.boardKey(board.puzzle) ?? 0) \(board.reference.milliseconds)")
        }
        XCTAssertEqual(pins, ["jigsawSudoku-beginner-5524458805961950498 17123543100074892758 108000",
                              "nonogram-expert-18446195895270488148 17471957580431303005 414000"])
    }
}
