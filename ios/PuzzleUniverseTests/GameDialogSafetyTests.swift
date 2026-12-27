import Foundation
import PuzzleCore
import XCTest
@testable import PuzzleUniverse

final class GameDialogSafetyTests: XCTestCase {
    func testLateDuplicateAdCallbackCannotFinishOrClearAnotherFlight() {
        var gate = GameDialogFlightGate()
        let first = UUID(), second = UUID()
        XCTAssertTrue(gate.begin(first))
        XCTAssertFalse(gate.begin(second))
        XCTAssertTrue(gate.beginFinish(first))
        XCTAssertTrue(gate.busy, "The gate stays reserved during async credit")
        XCTAssertFalse(gate.beginFinish(first), "Duplicate provider completion")
        XCTAssertFalse(gate.begin(second), "No new flight before the first action completes")
        gate.end(first)
        XCTAssertTrue(gate.begin(second))
        XCTAssertFalse(gate.beginFinish(first))
        gate.end(first)
        XCTAssertTrue(gate.owns(second), "Late callback must not clear a different presentation")
        XCTAssertTrue(gate.beginFinish(second))
        gate.end(second)
        XCTAssertFalse(gate.busy)
    }

    func testPresentedAdmissionEvidenceRejectsChangedCostAttemptRouteAndSave() {
        let day = DayKey(year: 2027, month: 2, day: 8)
        let route = GameRoute.daily(.sudoku, day, tier: .hard)
        func terms(route nextRoute: GameRoute? = nil, generation: Int = 5, day nextDay: DayKey? = nil,
                   retry: Bool = false, key: String = "first", cost: Int = 2,
                   voucher: Bool = true, streakKey: Bool = false) -> GameAdmissionEvidence {
            GameAdmissionEvidence(route: nextRoute ?? route, generation: generation, day: nextDay ?? day, difficulty: .hard,
                                  retry: retry, attemptKey: key, tokenCost: cost,
                                  allowVoucher: voucher, allowKey: streakKey)
        }
        let presented = terms()
        XCTAssertEqual(presented, terms())
        XCTAssertNotEqual(presented, terms(cost: 3))
        XCTAssertNotEqual(presented, terms(retry: true))
        XCTAssertNotEqual(presented, terms(key: "next"))
        XCTAssertNotEqual(presented, terms(generation: 6))
        XCTAssertNotEqual(presented, terms(day: day.offset(by: 1)))
        XCTAssertNotEqual(presented, terms(route: .daily(.maze, day, tier: .hard)))
        XCTAssertNotEqual(presented, terms(voucher: false))
        XCTAssertNotEqual(presented, terms(streakKey: true))
        XCTAssertTrue(presented.allows(.tokens))
        XCTAssertTrue(presented.allows(.streakAttempt))
        XCTAssertEqual(presented.photonDebit(for: .tokens), 2)
        XCTAssertEqual(presented.photonDebit(for: .streakAttempt), 0)
        XCTAssertFalse(presented.allows(.streakKey))
    }
}
