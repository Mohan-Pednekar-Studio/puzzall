import Foundation
import PuzzleCore

/// How a match travels in a bubble, and what the bubble says. The words are read by both
/// players, so they never say "you".
enum MatchLink {
    private static let base = "https://pentastellar.mohanpednekar.com/web/"

    static func url(for match: FriendMatch) -> URL? {
        guard let value = try? match.urlValue(), var parts = URLComponents(string: base) else { return nil }
        parts.queryItems = [URLQueryItem(name: "g", value: value)]
        return parts.url
    }

    /// Nil for anything that isn't a well-formed match.
    static func match(from url: URL) -> FriendMatch? {
        guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "g" })?.value else { return nil }
        return try? FriendMatch.decode(urlValue: value)
    }

    static func caption(for match: FriendMatch) -> String {
        "\(match.puzzle.kind.displayName), \(match.puzzle.difficulty.displayName)"
    }

    static func subcaption(for match: FriendMatch) -> String {
        switch (match.creatorResult, match.responderResult) {
        case (nil, nil): "Can you solve it?"
        case (let first?, nil): first.solved ? "Time to beat: \(time(first))" : "Not solved yet. Can you?"
        case (nil, let second?): second.solved ? "Solved in \(time(second))" : "Not solved"
        case (let first?, let second?): "\(label(first)) against \(label(second))"
        }
    }

    static func time(_ result: FriendMatch.Result) -> String { TimeInterval(result.seconds).clockString }

    static func label(_ result: FriendMatch.Result) -> String { result.solved ? time(result) : "not solved" }
}
