import Foundation

/// The legacy (practice) week's table: the player among the week's rivals. The League screen and
/// the Watch read the same one, so a place never differs between them.
public struct WeekStandings: Sendable {
    public struct Row: Identifiable, Hashable, Sendable {
        public let rank: Int
        public let name: String
        public let seconds: Double
        public let isPlayer: Bool
        public var id: Int { rank }
    }

    /// Days that count so far for the player and the rivals.
    public let days: Int
    public let rows: [Row]
    public var player: Row? { rows.first { $0.isPlayer } }

    /// The player wins ties. Without a solve yet the player is last, as settling the week would
    /// place them. Nil while the rivals are still being built.
    public init?(state: LeagueState, week: LeagueWeek, today: DayKey, field: [LeagueRival]?) {
        let first = state.firstDay(of: week)
        let counted = state.countedDays(today: today)
        days = counted - first
        // Nothing played yet: no table, and no need to wait for the rivals.
        guard days > 0 else { rows = []; return }
        guard let field else { return nil }
        let mine = state.weekSeconds(week, from: first, throughDay: counted)
        let solved = week.days.prefix(counted).dropFirst(first).contains { state.day($0).bestSeconds != nil }
        var entries = field.map { (name: $0.name, seconds: $0.seconds(from: first, throughDay: counted), isPlayer: false) }
        entries.sort { $0.seconds < $1.seconds }
        let place = solved ? (entries.firstIndex(where: { $0.seconds >= mine }) ?? entries.count) : entries.count
        entries.insert((name: "You", seconds: mine, isPlayer: true), at: place)
        rows = entries.enumerated().map { Row(rank: $0.offset + 1, name: $0.element.name, seconds: $0.element.seconds, isPlayer: $0.element.isPlayer) }
    }
}
