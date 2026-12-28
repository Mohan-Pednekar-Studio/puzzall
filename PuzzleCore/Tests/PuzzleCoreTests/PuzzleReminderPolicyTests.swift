import Foundation
import XCTest
@testable import PuzzleCore

final class PuzzleReminderPolicyTests: XCTestCase {
    private let india = TimeZone(identifier: "Asia/Kolkata")!
    private let utc = TimeZone(identifier: "Etc/UTC")!

    private func date(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }

    private func plan(
        now: Date,
        zone: TimeZone? = nil,
        preferred: Int = PuzzleReminderPolicy.defaultMinutes,
        enabled: Bool = true,
        authorized: Bool = true,
        daily: Bool = true,
        dailyDeadline: Date? = nil,
        league: Bool = false,
        leagueDeadline: Date? = nil,
        last: DayKey? = nil
    ) -> PuzzleReminderPlan? {
        PuzzleReminderPolicy.plan(
            now: now, timeZone: zone ?? india, preferredMinutes: preferred,
            enabled: enabled, authorized: authorized,
            dailyEligible: daily, dailyDeadline: dailyDeadline,
            leagueEligible: league, leagueDeadline: leagueDeadline,
            lastAttemptedDay: last
        )
    }

    func testPreferredClockAndCombinedContent() throws {
        let now = date("2027-01-04T12:00:00Z")
        let expires = date("2027-01-04T18:30:00Z")
        let monday = DayKey(year: 2027, month: 1, day: 4)
        let endOfWeek = CanonicalCalendar.globalLeague.boundary(of: monday.offset(by: 7))
        let result = try XCTUnwrap(plan(now: now, dailyDeadline: expires,
                                        league: true, leagueDeadline: endOfWeek))
        XCTAssertEqual(result.day, monday)
        XCTAssertEqual(result.fireDate, date("2027-01-04T13:00:00Z"))
        XCTAssertEqual(result.route, .both)
        XCTAssertEqual(plan(now: now, dailyDeadline: expires)?.route, .today)
        XCTAssertEqual(plan(now: now, daily: false, league: true, leagueDeadline: endOfWeek)?.route, .league)
    }

    func testQuietHoursClampEvenForMalformedMinutePreference() throws {
        let now = date("2027-01-04T01:00:00Z")
        let deadline = date("2027-01-04T18:30:00Z")
        XCTAssertEqual(PuzzleReminderPolicy.defaultMinutes, 1110)
        XCTAssertEqual(PuzzleReminderPolicy.clampMinutes(Int.min), 540)
        XCTAssertEqual(PuzzleReminderPolicy.clampMinutes(Int.max), 1200)
        XCTAssertEqual(try XCTUnwrap(plan(now: now, preferred: Int.min, dailyDeadline: deadline)).fireDate,
                       date("2027-01-04T03:30:00Z"))
        XCTAssertEqual(try XCTUnwrap(plan(now: now, preferred: Int.max, dailyDeadline: deadline)).fireDate,
                       date("2027-01-04T14:30:00Z"))
    }

    func testDisabledRevokedOrNoActionablePuzzleNeverSchedules() {
        let now = date("2027-01-04T12:00:00Z")
        let deadline = date("2027-01-04T18:30:00Z")
        XCTAssertNil(plan(now: now, enabled: false, dailyDeadline: deadline, league: true, leagueDeadline: deadline))
        XCTAssertNil(plan(now: now, authorized: false, dailyDeadline: deadline, league: true, leagueDeadline: deadline))
        // Deadline alone never makes a completed, locked or exhausted puzzle actionable.
        XCTAssertNil(plan(now: now, daily: false, dailyDeadline: deadline, league: false, leagueDeadline: deadline))
        XCTAssertNil(plan(now: now, dailyDeadline: nil, league: true, leagueDeadline: nil))
    }

    func testActualDeadlinesExclusiveAndIndependent() {
        let now = date("2027-01-04T12:00:00Z")
        let fire = date("2027-01-04T13:00:00Z")
        let later = date("2027-01-04T18:30:00Z")
        XCTAssertNil(plan(now: now, dailyDeadline: fire))
        XCTAssertNil(plan(now: now, dailyDeadline: fire.addingTimeInterval(-1)))
        XCTAssertEqual(plan(now: now, dailyDeadline: fire, league: true, leagueDeadline: later)?.route, .league)
        XCTAssertEqual(plan(now: now, dailyDeadline: later, league: true, leagueDeadline: fire)?.route, .today)
        XCTAssertEqual(plan(now: now, dailyDeadline: nil, league: true, leagueDeadline: later)?.route, .league)
        XCTAssertEqual(plan(now: now, dailyDeadline: fire.addingTimeInterval(1))?.route, .today)
    }

    func testNoCatchUpAfterPreferredTimeAndNoSecondReminderPerDay() {
        let monday = DayKey(year: 2027, month: 1, day: 4)
        let now = date("2027-01-04T12:00:00Z")
        let deadline = date("2027-01-05T18:30:00Z")
        XCTAssertNotNil(plan(now: now, dailyDeadline: deadline, last: monday.offset(by: -1)))
        XCTAssertNil(plan(now: now, dailyDeadline: deadline, last: monday))
        XCTAssertNil(plan(now: now, dailyDeadline: deadline, last: monday.offset(by: 1)))
        XCTAssertNil(plan(now: date("2027-01-04T13:00:00Z"), dailyDeadline: deadline))
        XCTAssertNil(plan(now: date("2027-01-04T13:00:01Z"), dailyDeadline: deadline))
        XCTAssertNil(plan(now: date("2027-01-04T18:29:59Z"), dailyDeadline: deadline))
        let tomorrow = plan(now: date("2027-01-05T03:30:00Z"), dailyDeadline: deadline, last: monday)
        XCTAssertEqual(tomorrow?.day, monday.offset(by: 1))
        XCTAssertEqual(tomorrow?.fireDate, date("2027-01-05T13:00:00Z"))
    }

    func testDSTUsesWallTimeOnSpringAndFallDays() throws {
        let ny = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let spring = try XCTUnwrap(plan(now: date("2027-03-14T12:00:00Z"), zone: ny,
                                         dailyDeadline: date("2027-03-15T04:00:00Z")))
        XCTAssertEqual(spring.day, DayKey(year: 2027, month: 3, day: 14))
        XCTAssertEqual(spring.fireDate, date("2027-03-14T22:30:00Z"))
        let fall = try XCTUnwrap(plan(now: date("2027-11-07T12:00:00Z"), zone: ny,
                                       dailyDeadline: date("2027-11-08T05:00:00Z")))
        XCTAssertEqual(fall.day, DayKey(year: 2027, month: 11, day: 7))
        XCTAssertEqual(fall.fireDate, date("2027-11-07T23:30:00Z"))
    }

    func testLocalDayIsIndependentOfAuthoritativeUTCDeadline() throws {
        let west = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let monday = DayKey(year: 2027, month: 1, day: 4)
        let deadline = CanonicalCalendar.globalLeague.boundary(of: monday)
        // UTC League closes Sunday at 16:00 local, before the default 18:30.
        let now = date("2027-01-03T22:00:00Z")
        XCTAssertEqual(PuzzleReminderPolicy.localDay(at: now, timeZone: west), monday.offset(by: -1))
        XCTAssertNil(plan(now: now, zone: west, daily: false, league: true, leagueDeadline: deadline))
        let result = try XCTUnwrap(plan(now: now, zone: west, preferred: 15 * 60, daily: false,
                                        league: true, leagueDeadline: deadline))
        XCTAssertEqual(result.day, monday.offset(by: -1))
        XCTAssertEqual(result.fireDate, date("2027-01-03T23:00:00Z"))
        XCTAssertEqual(PuzzleReminderPolicy.localDay(at: deadline, timeZone: utc), monday)
        XCTAssertEqual(PuzzleReminderPolicy.localDay(at: deadline, timeZone: west), monday.offset(by: -1))
    }

    func testWeekdayReleaseAndWeekendCatchUpUseActualEligibility() {
        let monday = DayKey(year: 2027, month: 1, day: 4)
        let closes = CanonicalCalendar.globalLeague.boundary(of: monday.offset(by: 7))
        let slots = WeeklyLeaguePolicy.announced(week: LeagueWeek(containing: monday), league: .asteroid)
        for dayIndex in 0..<7 {
            let day = monday.offset(by: dayIndex)
            let now = CanonicalCalendar.globalLeague.boundary(of: day).addingTimeInterval(12 * 3600)
            let released = slots.filter { $0.releaseInstant <= now }
            XCTAssertEqual(released.count, min(dayIndex + 1, 5))
            XCTAssertEqual(plan(now: now, zone: utc, daily: false, league: !released.isEmpty,
                                leagueDeadline: closes)?.route, .league)
            XCTAssertNil(plan(now: now, zone: utc, daily: false, league: false, leagueDeadline: closes))
        }
        XCTAssertNil(plan(now: closes.addingTimeInterval(12 * 3600), zone: utc, daily: false,
                          league: true, leagueDeadline: closes))
    }
    func testLedgerFutureCancellationAndReplacementDoNotConsumeDay() throws {
        let now = date("2027-01-04T12:00:00Z")
        let deadline = date("2027-01-04T18:30:00Z")
        let daily = try XCTUnwrap(plan(now: now, dailyDeadline: deadline))
        let combined = try XCTUnwrap(plan(now: now, dailyDeadline: deadline,
                                          league: true, leagueDeadline: deadline))
        var ledger = PuzzleReminderLedger()
        ledger.reserve(daily)
        ledger.advance(now: now)
        XCTAssertEqual(ledger.pending, daily)
        XCTAssertNil(ledger.lastAttemptedDay)
        ledger.reserve(nil)
        XCTAssertNil(ledger.pending)
        XCTAssertNil(ledger.lastAttemptedDay)
        ledger.reserve(combined)
        XCTAssertEqual(ledger.pending, combined)
        ledger.advance(now: combined.fireDate.addingTimeInterval(-1))
        XCTAssertEqual(ledger.pending, combined)
        XCTAssertNil(ledger.lastAttemptedDay)
    }

    func testLedgerRelaunchConsumesMissedSlotBeforeCancellation() throws {
        let now = date("2027-01-04T12:00:00Z")
        let deadline = date("2027-01-05T18:30:00Z")
        let reminder = try XCTUnwrap(plan(now: now, dailyDeadline: deadline))
        var ledger = PuzzleReminderLedger(pending: reminder)
        let saved = try JSONEncoder().encode(ledger)
        ledger = try JSONDecoder().decode(PuzzleReminderLedger.self, from: saved)
        XCTAssertEqual(ledger.pending, reminder)
        ledger.advance(now: reminder.fireDate)
        XCTAssertEqual(ledger.lastAttemptedDay, reminder.day)
        XCTAssertNil(ledger.pending)
        ledger.reserve(nil)
        ledger.reserve(reminder) // same day cannot return, even on rollback
        XCTAssertNil(ledger.pending)
        ledger.markAttempted(reminder.day.offset(by: -1))
        XCTAssertEqual(ledger.lastAttemptedDay, reminder.day)
        XCTAssertNil(plan(now: now, dailyDeadline: deadline, last: ledger.lastAttemptedDay))
        let tomorrow = try XCTUnwrap(plan(now: date("2027-01-05T03:30:00Z"), dailyDeadline: deadline,
                                          last: ledger.lastAttemptedDay))
        ledger.reserve(tomorrow)
        ledger.advance(now: tomorrow.fireDate.addingTimeInterval(3600))
        XCTAssertEqual(ledger.lastAttemptedDay, tomorrow.day)
        XCTAssertNil(ledger.pending)
    }
}
