import Foundation

// What the iPhone tells the Watch for its complications: the widgets' numbers, the Photon bank
// and the league place. Display only; nothing on the Watch writes any of it back.

public struct GlanceSnapshot: Codable, Hashable, Sendable {
    /// The player's place in this week's league.
    public struct Standing: Codable, Hashable, Sendable {
        public var league: League
        /// Nil until a day of the week counts.
        public var place: Int?
        public var size: Int
        /// Places 1 through this move up; 0 in the top league.
        public var promotes: Int
        /// The first place that drops; nil where nobody drops.
        public var dropsFrom: Int?
        public var ends: Date
        /// Simulated opponents: always said next to the place.
        public var practice: Bool

        public init(league: League, place: Int?, size: Int, promotes: Int, dropsFrom: Int?,
                    ends: Date, practice: Bool) {
            self.league = league
            self.place = place
            self.size = size
            self.promotes = promotes
            self.dropsFrom = dropsFrom
            self.ends = ends
            self.practice = practice
        }

        /// Nil unless `state` has joined a time-scored league. `field` may be nil while the
        /// rivals are being built, which leaves the place out.
        public init?(state: LeagueState, today: DayKey, field: [LeagueRival]?, ends: Date, practice: Bool) {
            guard state.hasJoined, !state.rulesVersion.isScoreBased else { return nil }
            let week = state.week ?? LeagueWeek(containing: today)
            let bands = LeagueRules.bands(in: state.league, version: state.rulesVersion)
            let standings = WeekStandings(state: state, week: week, today: today, field: field)
            self.init(league: state.league, place: standings?.player?.rank, size: LeagueRules.groupSize,
                      promotes: bands.up, dropsFrom: bands.down > 0 ? bands.up + bands.stay + 1 : nil,
                      ends: ends, practice: practice)
        }

        /// The line that matters from where the player stands.
        public var line: String {
            guard let place else { return "Play today's puzzle for a place" }
            if let dropsFrom, place >= dropsFrom { return "Drop zone from \(dropsFrom)" }
            if promotes > 0, place <= promotes { return "Moving up: top \(promotes)" }
            if let dropsFrom { return "Drop line at \(dropsFrom)" }
            return "Safe this week"
        }
    }

    /// The reward sky's days as plain day numbers, to stay well inside what the application
    /// context holds.
    public struct SkyDays: Codable, Hashable, Sendable {
        /// The newest days kept of each reward: four years.
        public static let limit = 1_461
        private var stars: [Int]
        private var nebulae: [Int]
        private var supernovae: [Int]

        public init(_ sky: PublicSky) {
            // Whole weeks of each run are dropped, so what's kept still groups as it did.
            func numbers(_ days: [DayKey]) -> [Int] {
                var weeks = DailyRewards.weeks(of: days)[...]
                var count = weeks.reduce(0) { $0 + $1.count }
                while count > Self.limit { count -= weeks.removeFirst().count }
                return weeks.flatMap { $0 }.map(\.dayNumber)
            }
            stars = numbers(sky.stars)
            nebulae = numbers(sky.nebulae)
            supernovae = numbers(sky.supernovae)
        }

        public var sky: PublicSky {
            func days(_ numbers: [Int]) -> [DayKey] { numbers.map { DayKey(dayNumber: $0) } }
            return PublicSky(stars: days(stars), nebulae: days(nebulae), supernovae: days(supernovae))
        }
    }

    public var today: WidgetSnapshot
    public var photons: TokenBank
    public var standing: Standing?
    public var sky: SkyDays?

    public init(today: WidgetSnapshot, photons: TokenBank, standing: Standing?, sky: PublicSky? = nil) {
        self.today = today
        self.sky = sky.map(SkyDays.init)
        // Only the Core: the Watch shows no Vault. A full bank restarts its clock at every
        // reading, so pin it and equal banks compare equal.
        let full = photons.stored >= photons.capacity
        self.photons = TokenBank(stored: photons.stored,
                                 since: full ? Date(timeIntervalSinceReferenceDate: 0) : photons.since,
                                 plan: photons.plan, leagueBonus: photons.leagueBonus)
        self.standing = standing
    }

    /// The league place while its week still runs.
    public func standing(at now: Date) -> Standing? {
        standing.flatMap { now < $0.ends ? $0 : nil }
    }
}

extension TokenBank {
    /// When the Core is full again; nil when it already is.
    public func fullRefill(at now: Date) -> Date? {
        let bank = settled(at: now)
        guard bank.stored < bank.capacity else { return nil }
        return bank.since.addingTimeInterval(Double(bank.capacity - bank.stored) * bank.plan.refill)
    }

    /// `now`, then each later moment the count goes up, until full or `limit` entries.
    public func refillMoments(from now: Date, limit: Int = 40) -> [Date] {
        var moments = [now]
        while moments.count < limit, let next = nextRefill(at: moments[moments.count - 1]),
              next > moments[moments.count - 1] {
            moments.append(next)
        }
        return moments
    }
}
