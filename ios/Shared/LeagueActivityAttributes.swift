import ActivityKit
import Foundation
import PuzzleCore

/// No player name, rank, puzzle contents, private account key or board seed is
/// displayed or shared. The opaque token only routes this specific attempt.
struct LeagueActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var openedAt: Date
        var expiresAt: Date
        var penaltySeconds: TimeInterval
        var practice: Bool
    }
    let token: String
    let league: League

    var resumeURL: URL? { URL(string: "pentastellar://league-attempt/\(token)") }
}
