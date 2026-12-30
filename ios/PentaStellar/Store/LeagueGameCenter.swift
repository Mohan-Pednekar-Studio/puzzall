import Foundation

/// Legacy time boards are not proof of fair competition. Keep the reserved
/// identifier solely so the canonical provider refuses to use it.
enum LeagueGameCenter {
    static let weeklyLeaderboardID = "pentastellar.league.weekly"

    static func discardLegacyCache(defaults: UserDefaults) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("pentastellar.league-players.") {
            defaults.removeObject(forKey: key)
        }
    }
}
