import Foundation

/// What the Watch asks the iPhone about friends' hint requests and challenges. Only the iPhone talks to Game
/// Center: the Watch shows what it is told and names a place to look.
public enum WatchHintAsk: Codable, Hashable, Sendable {
    /// Hint requests alone, as Watch apps without challenges ask.
    case list
    /// Hint requests and challenges in one read.
    case waiting
    case board(id: String)
    case answer(id: String, hint: FriendHint)
}

/// A friend waiting for a hint, as the Watch lists it.
public struct WatchHintRequest: Codable, Hashable, Sendable, Identifiable {
    public struct Choice: Codable, Hashable, Sendable {
        public let hint: FriendHint
        public let label: String
    }

    /// The Game Center match.
    public let id: String
    public let friend: String
    public let title: String
    public let choices: [Choice]

    public init(id: String, friend: String, title: String, puzzle: Puzzle) {
        self.id = id
        self.friend = String(friend.prefix(40))
        self.title = title
        choices = FriendHint.choices(for: puzzle).map { Choice(hint: $0, label: $0.label(for: puzzle)) }
    }
}

/// A friend's puzzle challenge waiting to be played on the iPhone. It carries no board, time or
/// result: the Watch only says who is waiting and where to play.
public struct WatchChallenge: Codable, Hashable, Sendable, Identifiable {
    /// The Game Center match.
    public let id: String
    public let friend: String
    public let title: String

    public init(id: String, friend: String, title: String) {
        self.id = id
        self.friend = String(friend.prefix(40))
        self.title = title
    }

    /// One row a match, however often it is reported, and no more than a message holds.
    public static func rows(_ challenges: [WatchChallenge]) -> [WatchChallenge] {
        var seen: Set<String> = []
        return Array(challenges.filter { seen.insert($0.id).inserted }.prefix(WatchHintLink.maxRequests))
    }
}

public enum WatchHintReply: Codable, Hashable, Sendable {
    case requests([WatchHintRequest])
    case waiting([WatchHintRequest], challenges: [WatchChallenge])
    /// A picture of the friend's board.
    case board(Data)
    case sent
    case signedOut
    /// Answered elsewhere, withdrawn, or another account's.
    case gone
    case failed
}

/// What the Watch shows as waiting. A challenge row names a friend of whoever was signed in on the
/// iPhone when it was read, so it lasts only until the next read starts or the screen is left.
public struct WatchWaiting: Sendable {
    public private(set) var requests: [WatchHintRequest] = []
    public private(set) var challenges: [WatchChallenge] = []
    private var generation = 0

    public init() {}

    /// Starts a read. Only the reply to the latest one is taken.
    public mutating func begin() -> Int {
        clearChallenges()
        return generation
    }

    /// Also drops any read still on its way.
    public mutating func clearChallenges() {
        generation += 1
        challenges = []
    }

    /// Nil, cancelled, failed and unrelated replies bring no challenges back. Hint rows stay as
    /// they were unless the reply replaces them.
    public mutating func finish(_ reply: WatchHintReply?, of read: Int, cancelled: Bool) {
        guard read == generation, !cancelled else { return }
        switch reply {
        case .waiting(let hints, let sent): requests = hints; challenges = sent
        case .requests(let hints): requests = hints
        case .signedOut: requests = []
        default: break
        }
    }

    public mutating func remove(request id: String) { requests.removeAll { $0.id == id } }
}

/// The one key both sides put their message under.
public enum WatchHintLink {
    public static let key = "puzzall.friend-hints"
    public static let maxRequests = 5
    /// A live Watch message carries little more than this.
    public static let maxBytes = 50_000

    public static func message(_ value: some Encodable) -> [String: Any] {
        guard let data = try? JSONEncoder().encode(value), data.count <= maxBytes else { return [:] }
        return [key: data]
    }

    public static func value<T: Decodable>(_ type: T.Type, in message: [String: Any]) -> T? {
        guard let data = message[key] as? Data, data.count <= maxBytes else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

extension FriendMatch {
    /// What the friend's phone, and so their wrist, is told when this is sent to them.
    public var sentNotice: String { mode == .help ? "Can you give me a hint?" : "Sent you a puzzle challenge." }

    /// Told to the sender once it is answered.
    public var answeredNotice: String { mode == .help ? "Sent you a hint." : "Finished your puzzle challenge." }

    /// The turn message when a game is closed. Cleaning up after a failed send is nobody's choice,
    /// so it says nothing new: a hint request keeps its question and a race has no message.
    public func closeNotice(deliberate: Bool) -> String? {
        if deliberate { return "Closed a puzzle." }
        return mode == .help ? sentNotice : nil
    }

    /// A race someone else sent that `player` can still answer.
    public func isChallenge(for player: String) -> Bool {
        mode == .race && !isFinished && creator != player && (responder == nil || responder == player)
    }

    /// The asker's board as they left it, built by replaying their entries on the puzzle.
    public func askerSession(_ puzzle: Puzzle) -> GameSession? {
        var session = GameSession(puzzle: puzzle)
        guard !puzzle.kind.isMoveBased, let entries = board, entries.count == puzzle.cellCount else { return nil }
        for (cell, value) in entries.enumerated() where !session.isGiven(cell) && value != session.entries[cell] {
            session.set(cell, to: value.flatMap { puzzle.symbols.contains($0) ? $0 : nil })
        }
        return session
    }
}
