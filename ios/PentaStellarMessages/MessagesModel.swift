import Foundation
import Observation
import PuzzleCore
import UIKit

/// What the Messages app is showing, and the one puzzle being played.
@MainActor
@Observable
final class MessagesModel {
    enum Screen: Equatable {
        case compose
        case match(FriendMatch)
        case unsupported
    }

    /// A run kept on this device, so closing Messages neither loses the board nor stops the clock.
    private struct Run: Codable {
        var match: FriendMatch
        var started: Date
        var session: GameSession
        var result: FriendMatch.Result?
    }

    private(set) var screen: Screen = .compose
    private(set) var session: GameSession?
    private(set) var result: FriendMatch.Result?
    private(set) var building = false
    private(set) var failed = false
    var input = BoardInput()
    var isExpanded = false
    var kind: PuzzleKind = .sudoku
    var difficulty: Difficulty = .beginner

    @ObservationIgnored var expand: () -> Void = {}
    @ObservationIgnored var insert: (FriendMatch, UIImage?) async -> Bool = { _, _ in false }
    @ObservationIgnored private var me = ""
    @ObservationIgnored private var started: Date?
    @ObservationIgnored private let defaults = UserDefaults.standard

    private static func key(_ id: UUID) -> String { "pentastellar.messages.run.\(id.uuidString)" }
    /// The sender's own run that isn't in any bubble yet, so it has to be found again.
    private static let draftKey = "pentastellar.messages.draft"

    var match: FriendMatch? {
        if case .match(let match) = screen { match } else { nil }
    }

    func isMe(_ player: String) -> Bool { player == me }

    /// Whether this player still has a turn in the match on screen.
    var canPlay: Bool {
        guard let match, match.mode == .race, result == nil else { return false }
        // The sender plays before sending or not at all, so nobody plays knowing the other time.
        if match.creator == me { return false }
        return match.responderResult == nil && (match.responder == nil || match.responder == me)
    }

    /// The match as it should be sent with this player's time in it.
    var reply: FriendMatch? {
        guard var match, let result else { return nil }
        if match.result(of: me) == nil, (try? match.record(result, by: me)) == nil { return nil }
        return match
    }

    func open(_ url: URL?, me: String) {
        self.me = me
        failed = false
        guard let url else {
            // Keep a game in progress; otherwise bring back an unsent run or offer a new one.
            guard session == nil else { return }
            screen = .compose
            if let id = defaults.string(forKey: Self.draftKey).flatMap(UUID.init(uuidString:)),
               let run = saved(id), run.match.creator == me {
                show(run.match)
            }
            return
        }
        guard let match = MatchLink.match(from: url), match.mode == .race else {
            clear()
            screen = .unsupported
            return
        }
        show(match)
    }

    func newPuzzle() {
        defaults.removeObject(forKey: Self.draftKey)
        clear()
        screen = .compose
    }

    /// Sends a puzzle without playing it first.
    func challenge() {
        let match = FriendMatch.race(SharedPuzzle.random(kind: kind, difficulty: difficulty), from: me)
        send(match)
    }

    /// Plays first; the time goes out with the puzzle.
    func playFirst() {
        clear()
        screen = .match(FriendMatch.race(SharedPuzzle.random(kind: kind, difficulty: difficulty), from: me))
        start()
    }

    func start() {
        guard let match, !building, session == nil else { return }
        building = true
        expand()
        let shared = match.puzzle
        Task {
            let board = await Task.detached { shared.puzzle() }.value
            building = false
            guard self.match?.id == match.id, session == nil else { return }
            guard let board else {
                screen = .unsupported
                return
            }
            session = GameSession(puzzle: board)
            started = .now
            keep()
            Haptics.shared.play(.countdownGo)
        }
    }

    func tick() {
        guard let started, var next = session, !next.completed, result == nil else { return }
        next.elapsed = Date.now.timeIntervalSince(started)
        session = next
    }

    func perform(_ action: CanonicalBoardAction) -> Bool {
        tick()
        guard result == nil, let session, let next = action.played(on: session) else { return false }
        self.session = next
        keep()
        if next.completed {
            end(solved: true)
            Haptics.shared.play(.solved)
        }
        return true
    }

    func giveUp() {
        tick()
        end(solved: false)
    }

    func sendResult(image: UIImage?) {
        guard let reply else { return }
        send(reply, image: image)
    }

    private func send(_ match: FriendMatch, image: UIImage? = nil) {
        failed = false
        Task {
            if await insert(match, image ?? BubbleArt.image(for: match.puzzle.kind)) {
                defaults.removeObject(forKey: Self.draftKey)
                if result == nil { screen = .compose }
            } else {
                failed = true
            }
        }
    }

    private func saved(_ id: UUID) -> Run? {
        defaults.data(forKey: Self.key(id)).flatMap { try? JSONDecoder().decode(Run.self, from: $0) }
    }

    private func show(_ match: FriendMatch) {
        let run = saved(match.id)
        clear()
        screen = .match(match)
        // A bubble that already carries this player's time has nothing left to restore.
        guard match.result(of: me) == nil, let run,
              run.match.puzzle == match.puzzle, run.match.creator == match.creator else { return }
        session = run.session
        started = run.started
        result = run.result
        if result == nil, run.session.completed { end(solved: true) } else { tick() }
    }

    private func end(solved: Bool) {
        guard let session, result == nil else { return }
        let seconds = min(Int(session.effectiveElapsed.rounded()), FriendMatch.seconds.upperBound)
        result = FriendMatch.Result(seconds: seconds, solved: solved)
        keep()
    }

    private func keep() {
        guard let match, let started, let session,
              let data = try? JSONEncoder().encode(Run(match: match, started: started, session: session, result: result))
        else { return }
        defaults.set(data, forKey: Self.key(match.id))
        if match.creator == me { defaults.set(match.id.uuidString, forKey: Self.draftKey) }
    }

    private func clear() {
        session = nil
        result = nil
        started = nil
        input = BoardInput()
    }
}
