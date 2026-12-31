import XCTest
@testable import PuzzleCore

final class GlanceSnapshotTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 1_000_000)

    private func today() -> WidgetSnapshot {
        WidgetSnapshot(day: DayKey(date: now), playerSeed: 1, level: DailyChallenge.tiers[0], solved: [],
                       streak: 3, freezes: 0, dayDone: false)
    }

    func testRefillMomentsRunUntilFull() {
        let bank = TokenBank(stored: 7, since: now)
        XCTAssertEqual(bank.fullRefill(at: now), now.addingTimeInterval(3 * 3600))
        XCTAssertEqual(bank.refillMoments(from: now),
                       (0...3).map { now.addingTimeInterval(Double($0) * 3600) })
        XCTAssertEqual(bank.refillMoments(from: now, limit: 2).count, 2)
        XCTAssertNil(TokenBank(since: now).fullRefill(at: now))
        XCTAssertEqual(TokenBank(since: now).refillMoments(from: now), [now])
    }

    func testFullBanksCompareEqualWhenEverRead() {
        let first = GlanceSnapshot(today: today(), photons: TokenBank(since: now), standing: nil)
        let later = GlanceSnapshot(today: today(), photons: TokenBank(since: now.addingTimeInterval(90)), standing: nil)
        XCTAssertEqual(first, later)
        let decoded = try? JSONDecoder().decode(GlanceSnapshot.self, from: JSONEncoder().encode(first))
        XCTAssertEqual(decoded, first)
    }

    func testTheSkyArrivesAsItLeft() throws {
        let days = (0..<9).map { DayKey(year: 2026, month: 3, day: 1).offset(by: $0) }
        let sky = PublicSky(stars: days, nebulae: [days[1]], supernovae: [days[2]])
        let sent = GlanceSnapshot(today: today(), photons: TokenBank(since: now), standing: nil, sky: sky)
        let data = try JSONEncoder().encode(sent)
        XCTAssertEqual(try JSONDecoder().decode(GlanceSnapshot.self, from: data).sky?.sky, sky)
        // A decade of every reward still fits the application context.
        let long = (0..<3_660).map { DayKey(year: 2026, month: 1, day: 1).offset(by: $0) }
        let decade = GlanceSnapshot.SkyDays(PublicSky(stars: long, nebulae: long, supernovae: long))
        XCTAssertLessThan(try JSONEncoder().encode(decade).count, 40_000)
        XCTAssertEqual(decade.sky.stars.last, long.last)
        XCTAssertLessThanOrEqual(decade.sky.stars.count, GlanceSnapshot.SkyDays.limit)
        XCTAssertEqual(DailyRewards.constellationGroups(stars: decade.sky.stars),
                       Array(DailyRewards.constellationGroups(stars: long).suffix(decade.sky.stars.count / 7)))
    }

    func testOnlyTheCoreGoesToTheWatch() {
        let bank = TokenBank(stored: 4, since: now, plan: .infinity, purchased: 50, earned: 5, leagueBonus: 2)
        let sent = GlanceSnapshot(today: today(), photons: bank, standing: nil).photons
        XCTAssertEqual(sent.reserve, 0)
        XCTAssertEqual(sent.stored, 4)
        XCTAssertEqual(sent.capacity, bank.capacity)
        XCTAssertEqual(sent.nextRefill(at: now), bank.nextRefill(at: now))
    }

    func testStandingLineAndWeekEnd() {
        var standing = GlanceSnapshot.Standing(league: .asteroid, place: nil, size: 100, promotes: 20,
                                               dropsFrom: 81, ends: now, practice: true)
        XCTAssertEqual(standing.line, "Play today's puzzle for a place")
        standing.place = 20
        XCTAssertEqual(standing.line, "Moving up: top 20")
        standing.place = 50
        XCTAssertEqual(standing.line, "Drop line at 81")
        standing.place = 81
        XCTAssertEqual(standing.line, "Drop zone from 81")
        standing.dropsFrom = nil
        XCTAssertEqual(standing.line, "Safe this week")
        let snapshot = GlanceSnapshot(today: today(), photons: TokenBank(since: now), standing: standing)
        XCTAssertNil(snapshot.standing(at: now))
        XCTAssertNotNil(snapshot.standing(at: now.addingTimeInterval(-1)))
    }

    func testNoStandingBeforeJoining() {
        XCTAssertNil(GlanceSnapshot.Standing(state: LeagueState(), today: DayKey(date: now), field: nil,
                                             ends: now, practice: true))
    }

    func testStandingMatchesTheTable() throws {
        var state = LeagueState()
        let day = DayKey(year: 2026, month: 12, day: 28)
        state.join(today: day)
        let attempt = try XCTUnwrap(state.startAttempt(today: day))
        state.markOpened(attempt, at: 100)
        XCTAssertTrue(state.recordSolve(attempt, at: 130, played: 30, aided: false, today: day))
        let week = try XCTUnwrap(state.week)
        let field = [LeagueRival(name: "Fast", days: Array(repeating: 1, count: 7)),
                     LeagueRival(name: "Slow", days: Array(repeating: 1_700, count: 7))]
        let table = try XCTUnwrap(WeekStandings(state: state, week: week, today: day, field: field))
        XCTAssertEqual(table.rows.map(\.name), ["Fast", "You", "Slow"])
        let standing = try XCTUnwrap(GlanceSnapshot.Standing(state: state, today: day, field: field, ends: now,
                                                             practice: true))
        XCTAssertEqual(standing.place, 2)
        XCTAssertEqual(standing.size, LeagueRules.groupSize)
        // Rivals still being built: the league shows without a place.
        XCTAssertNil(try XCTUnwrap(GlanceSnapshot.Standing(state: state, today: day, field: nil, ends: now,
                                                           practice: true)).place)
    }
}
