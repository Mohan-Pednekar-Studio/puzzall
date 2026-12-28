import Foundation

/// Actionable content at the planned reminder time. A combined reminder
/// opens a neutral landing/choice and never starts an attempt.
public enum PuzzleReminderRoute: String, Codable, Hashable, Sendable {
    case today, league, both
}

public struct PuzzleReminderPlan: Codable, Hashable, Sendable {
    /// Device-local Gregorian civil day, distinct from authoritative puzzle days.
    public let day: DayKey
    public let fireDate: Date
    public let route: PuzzleReminderRoute
}

/// Pure local-reminder timing and deduplication. The caller owns permission,
/// delivery/pending state, and authoritative content eligibility. Practice
/// competition is never evidence of ranked eligibility.
public enum PuzzleReminderPolicy {
    public static let defaultMinutes = 18 * 60 + 30
    public static let earliestMinutes = 9 * 60
    public static let latestMinutes = 20 * 60

    public static func clampMinutes(_ minutes: Int) -> Int {
        min(latestMinutes, max(earliestMinutes, minutes))
    }

    private static func calendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    public static func localDay(at date: Date, timeZone: TimeZone) -> DayKey {
        DayKey(date: date, calendar: calendar(in: timeZone))
    }

    /// Schedule only the current local day's chosen minute, strictly after now
    /// and strictly before each qualifying content deadline. Never catch up a
    /// missed slot or substitute local midnight for a pinned Daily/UTC League
    /// boundary. Missing deadline evidence fails closed for that mode.
    ///
    /// lastAttemptedDay is the high-water mark of consumed slots on this device
    /// (delivered, or already reached/missed). Still-pending future requests
    /// may be reconciled before their scheduled time; they are not consumed.
    /// Clock rollback cannot re-open a consumed day.
    public static func plan(
        now: Date,
        timeZone: TimeZone,
        preferredMinutes: Int = defaultMinutes,
        enabled: Bool,
        authorized: Bool,
        dailyEligible: Bool,
        dailyDeadline: Date?,
        leagueEligible: Bool,
        leagueDeadline: Date?,
        lastAttemptedDay: DayKey? = nil
    ) -> PuzzleReminderPlan? {
        guard enabled, authorized, now.timeIntervalSince1970.isFinite else { return nil }
        let calendar = calendar(in: timeZone)
        let day = DayKey(date: now, calendar: calendar)
        if let lastAttemptedDay, lastAttemptedDay >= day { return nil }
        guard let interval = calendar.dateInterval(of: .day, for: now) else { return nil }
        let minutes = clampMinutes(preferredMinutes)
        // Wall-clock matching, not elapsed seconds since midnight. DST can
        // make a civil day 23 or 25 hours. If the chosen minute does not exist,
        // skip it; if it occurs twice, use only its first occurrence.
        let wallTime = DateComponents(hour: minutes / 60, minute: minutes % 60, second: 0)
        guard let fireDate = calendar.nextDate(
            after: interval.start.addingTimeInterval(-1),
            matching: wallTime,
            matchingPolicy: .strict,
            repeatedTimePolicy: .first,
            direction: .forward
        ), fireDate >= interval.start, fireDate < interval.end, fireDate > now else { return nil }

        func remainsActionable(_ eligible: Bool, until deadline: Date?) -> Bool {
            guard eligible, let deadline, deadline.timeIntervalSince1970.isFinite else { return false }
            return fireDate < deadline
        }

        let daily = remainsActionable(dailyEligible, until: dailyDeadline)
        let league = remainsActionable(leagueEligible, until: leagueDeadline)
        let route: PuzzleReminderRoute
        switch (daily, league) {
        case (true, true): route = .both
        case (true, false): route = .today
        case (false, true): route = .league
        case (false, false): return nil
        }
        return PuzzleReminderPlan(day: day, fireDate: fireDate, route: route)
    }
}

/// Durable per-device accounting for exactly one reminder slot per civil day.
/// A reserved future request remains editable; a reached slot is consumed
/// even if the OS muted/delayed it or the app was not running.
public struct PuzzleReminderLedger: Codable, Hashable, Sendable {
    public private(set) var lastAttemptedDay: DayKey?
    public private(set) var pending: PuzzleReminderPlan?

    public init(lastAttemptedDay: DayKey? = nil, pending: PuzzleReminderPlan? = nil) {
        self.lastAttemptedDay = lastAttemptedDay
        self.pending = nil
        reserve(pending)
    }

    /// Reconcile time before clearing/replacing a pending request, including
    /// after relaunch. A reached date does not schedule a catch-up.
    public mutating func advance(now: Date) {
        if let pending, pending.fireDate <= now {
            markAttempted(pending.day)
        }
    }

    public mutating func markAttempted(_ day: DayKey) {
        if lastAttemptedDay.map({ $0 < day }) ?? true {
            lastAttemptedDay = day
        }
        if let pending, let lastAttemptedDay, pending.day <= lastAttemptedDay {
            self.pending = nil
        }
    }

    /// Replace/cancel a still-future reservation without consuming a slot.
    /// The caller must advance the ledger before changing its reservation.
    /// Requests on already-consumed days are refused.
    public mutating func reserve(_ plan: PuzzleReminderPlan?) {
        if let plan, let lastAttemptedDay, plan.day <= lastAttemptedDay { return }
        pending = plan
    }
}
