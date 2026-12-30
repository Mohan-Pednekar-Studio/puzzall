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

    /// Nil for anything that isn't a well-formed match. It builds the puzzle to check it, so
    /// call it off the main thread.
    static func match(from url: URL) -> FriendMatch? {
        value(in: url).flatMap { try? FriendMatch.decode(urlValue: $0) }
    }

    /// Which match a bubble carries and who has answered it, read without building the puzzle.
    /// Only for comparing bubbles: nothing in it is checked.
    static func peek(_ url: URL) -> UUID? { fields(url)?.id }

    static func responder(_ url: URL) -> String? { fields(url)?.responder }

    private struct Fields: Decodable {
        let id: UUID
        let responder: String?
    }

    private static func value(in url: URL) -> String? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "g" }?.value
    }

    private static func fields(_ url: URL) -> Fields? {
        guard var base64 = value(in: url)?.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/"),
              base64.utf8.count <= 8192 else { return nil }
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        return Data(base64Encoded: base64).flatMap { try? JSONDecoder().decode(Fields.self, from: $0) }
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
