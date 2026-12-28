import Foundation

/// A voluntary, device-local presentation feature. This policy cannot start an
/// attempt, spend Photons, claim progress or modify a competitive ledger.
public enum PuzzleReminderReleasePolicy {
    public static let publicEnabled = false
}

public struct PuzzleReminderOpportunity: Hashable, Sendable {
    public let count: Int
    public let hasResume: Bool
    /// Absolute deadline of this known opportunity; never schedule after it.
    public let expiresAt: Date

    public init(count: Int, hasResume: Bool = false, expiresAt: Date) {
        self.count = max(0, count); self.hasResume = hasResume; self.expiresAt = expiresAt
    }

    public func isActionable(at date: Date) -> Bool { count > 0 && date < expiresAt }
}

public enum PuzzleReminderPolicy {
    public static let defaultMinute = 18 * 60 + 30
    public static let quietStart = 9 * 60
    public static let quietEnd = 20 * 60

    public struct DailySlot: Sendable {
        public let open: Bool, cleared: Bool, precleared: Bool, accessible: Bool, affordable: Bool, resumable: Bool
        public init(open: Bool, cleared: Bool, precleared: Bool, accessible: Bool,
                    affordable: Bool, resumable: Bool) {
            self.open = open; self.cleared = cleared; self.precleared = precleared
            self.accessible = accessible; self.affordable = affordable; self.resumable = resumable
        }
        var actionable: Bool { open && !cleared && !precleared && accessible && (affordable || resumable) }
    }

    /// Only the primary, actually eligible slots count. Neither paid skips nor optional
    /// extra puzzles create an obligation. A started slot remains resumable without a debit.
    public static func daily(slots: [DailySlot], expiresAt: Date) -> PuzzleReminderOpportunity {
        let available = slots.filter(\.actionable)
        return .init(count: available.count, hasResume: available.contains(where: \.resumable), expiresAt: expiresAt)
    }

    /// Current weekday's newly released puzzle, or remaining released slots on the weekend.
    /// A genuine open unsolved attempt can always be resumed; practice and unjoined players
    /// never create an OS notification, even if their local preview has a ledger.
    public static func league(ledger: WeeklyLeagueLedger?, entry: WeeklyLeagueEntry?, joined: Bool,
                              rankedAvailable: Bool, at date: Date) -> PuzzleReminderOpportunity? {
        guard rankedAvailable, joined, let ledger, let entry, ledger.isRanked, ledger.isValid,
              ledger.playerKey == entry.playerKey,
              let day = WeeklyLeaguePolicy.utcDay(at: date.timeIntervalSince1970), ledger.week.contains(day) else { return nil }
        let active = ledger.openAttempt
        let slots = ledger.announced.filter { slot in
            guard !ledger.completedSlots.contains(slot.number), slot.releasedOn <= day else { return false }
            if let active { return active.slot == slot }
            guard day.isoWeekday >= 6 || slot.releasedOn == day || slot.number == 6 else { return false }
            return ledger.available(slot, at: date.timeIntervalSince1970, entry: entry)
        }
        let weekEnd = CanonicalCalendar.globalLeague.boundary(of: ledger.week.next.monday)
        // A weekday notification cannot outlive its released-day context.
        let dayEnd = CanonicalCalendar.globalLeague.boundary(of: day.offset(by: 1))
        return .init(count: slots.count, hasResume: active != nil && !slots.isEmpty,
                     expiresAt: min(weekEnd, dayEnd))
    }

    public enum Destination: String, Codable, Hashable, Sendable { case today, league, both }

    public struct Plan: Hashable, Sendable {
        public let date: Date
        public let day: DayKey
        public let destination: Destination
        public let hasResume: Bool

        public var message: String {
            switch destination {
            case .today: hasResume ? "Your Daily puzzle is ready to resume." : "Today's puzzles are here whenever you're ready."
            case .league: hasResume ? "Your League puzzle is ready to resume." : "A League puzzle is available when you have time."
            case .both: "Daily and League puzzles are available when you have time."
            }
        }
    }

    public static func clampedMinute(_ minute: Int) -> Int { min(quietEnd - 1, max(quietStart, minute)) }

    /// One shot, on the current local civil day only. Never manufacture a future day's
    /// eligibility or roll an expired request forward. Using the real Gregorian calendar
    /// with the current timezone preserves local civil time at DST boundaries.
    public static func plan(now: Date, calendar input: Calendar = .current, minute: Int = defaultMinute,
                            enabled: Bool, authorized: Bool, lastReservedFire: Date? = nil,
                            lastLeagueReservedFire: Date? = nil, daily: PuzzleReminderOpportunity?, league: PuzzleReminderOpportunity?) -> Plan? {
        guard enabled, authorized else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = input.timeZone
        let day = DayKey(date: now, calendar: calendar)
        if let lastReservedFire, lastReservedFire <= now,
           DayKey(date: lastReservedFire, calendar: calendar) == day { return nil }
        let time = clampedMinute(minute)
        let start = calendar.startOfDay(for: now)
        guard let fire = calendar.date(bySettingHour: time / 60, minute: time % 60, second: 0,
                                       of: start, matchingPolicy: .strict, repeatedTimePolicy: .first, direction: .forward),
              fire > now, DayKey(date: fire, calendar: calendar) == day else { return nil }
        let d = daily?.isActionable(at: fire) == true
        var l = league?.isActionable(at: fire) == true
        if let prior = lastLeagueReservedFire, prior <= now,
           let leagueDay = WeeklyLeaguePolicy.utcDay(at: fire.timeIntervalSince1970),
           let priorDay = WeeklyLeaguePolicy.utcDay(at: prior.timeIntervalSince1970),
           leagueDay.isoWeekday >= 6, priorDay.isoWeekday >= 6,
           LeagueWeek(containing: leagueDay) == LeagueWeek(containing: priorDay) { l = false }
        guard d || l else { return nil }
        return .init(date: fire, day: day, destination: d && l ? .both : d ? .today : .league,
                     hasResume: (d && daily?.hasResume == true) || (l && league?.hasResume == true))
    }
}
