import XCTest
@testable import PuzzleCore

final class WeeklyLeaguePolicyV5Tests: XCTestCase {
    private let week = LeagueWeek(containing: DayKey(year:2027,month:1,day:4))

    func testEveryLeagueCanAnnounceFiveActualDistinctFamilyBands() throws {
        for league in League.allCases {
            let slots = try XCTUnwrap(WeeklyLeaguePolicyV5.announced(week:week,league:league))
            XCTAssertEqual(slots.count,5)
            XCTAssertEqual(Set(slots.map(\.family)).count,5)
            for slot in slots { XCTAssertTrue(CalibratedPuzzleGenerator.supports(slot.tier.difficulty!,for:slot.family)) }
            XCTAssertEqual(Optional(slots),WeeklyLeaguePolicyV5.announced(week:week,league:league))
        }
        XCTAssertEqual(WeeklyLeaguePolicy.version,4)
    }

    func testSixthDescriptorRemainsHiddenUntilAllFirstFiveAreComplete() {
        XCTAssertNil(WeeklyLeaguePolicyV5.singularSlot(week:week,league:.singularity,completed:[1,2,3,4],ranked:true))
        XCTAssertNil(WeeklyLeaguePolicyV5.singularSlot(week:week,league:.singularity,completed:Set(1...5),ranked:false))
        let six = WeeklyLeaguePolicyV5.singularSlot(week:week,league:.singularity,completed:Set(1...5),ranked:true)
        XCTAssertEqual(six?.number,6)
        XCTAssertEqual(six?.tier,.singular)
        XCTAssertEqual(six?.family,.nonogram)
    }

    func testOrdinaryPreparationIsVersionedAndActualBandNotNominalLabel() throws {
        let slot = try XCTUnwrap(WeeklyLeaguePolicyV5.announced(week:week,league:.asteroid)?.first)
        let attempt = try XCTUnwrap(WeeklyLeaguePolicyV5.prepareAttempt(week:week,league:.asteroid,slot:slot,playerKey:17,
             ordinal:1,completed:[],ranked:true))
        XCTAssertEqual(attempt.version,5)
        XCTAssertEqual(attempt.generatorVersion,2)
        XCTAssertEqual(attempt.puzzle.difficulty,.beginner)
        XCTAssertTrue(PuzzleValidator.validate(attempt.puzzle).isValid)
        XCTAssertEqual(attempt.reference,LeagueScoring.reference(for:attempt.puzzle))
        XCTAssertEqual(Optional(attempt),WeeklyLeaguePolicyV5.prepareAttempt(week:week,league:.asteroid,slot:slot,playerKey:17,
             ordinal:1,completed:[],ranked:true))
    }
}
