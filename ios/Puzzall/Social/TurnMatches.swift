import GameKit
import Observation
import PuzzallKit

/// Turn-by-turn games with friends (Game Center): sent puzzles, duels and hint requests.
@MainActor
@Observable
final class TurnMatches {
    static let shared = TurnMatches()

    struct Item: Identifiable {
        let game: GKTurnBasedMatch
        let match: FriendMatch
        let scope: SocialAccountScope
        /// The hint in words, worked out once: it takes building the puzzle.
        let hintText: String?
        var id: String { game.matchID }

        @MainActor var sentByMe: Bool { GameCenter.isCurrent(scope) && match.creator == scope.identity }
        /// The sender took it back: Game Center forfeits only their side.
        var withdrawn: Bool {
            !match.isFinished && game.participants.contains {
                $0.player?.gamePlayerID == match.creator && $0.matchOutcome == GKTurnBasedMatch.Outcome.quit
            }
        }
        @MainActor var needsMe: Bool {
            GameCenter.isCurrent(scope) && !withdrawn && game.status != .ended &&
                game.currentParticipant?.player?.gamePlayerID == scope.identity
        }
        @MainActor var opponentName: String {
            game.participants.compactMap(\.player)
                .first { $0.gamePlayerID != scope.identity }?.displayName ?? "A player"
        }
    }

    private(set) var items: [Item] = []
    private(set) var failed = false
    /// Only a successful read for this account and revision can supply a Profile activity count.
    private(set) var confirmedScope: SocialAccountScope?
    @ObservationIgnored private var readFence = SocialReadFence()

    private init() {}

    func resetForAccount(_ key: String?) {
        if readFence.update(identity: key) { items = []; failed = false; confirmedScope = nil }
    }

    func refresh() async {
        let key = GameCenter.actualAccount
        resetForAccount(key)
        guard let key, let scope = GameCenter.accountScope, scope.identity == key,
              let token = readFence.begin(identity: key) else { return }
        confirmedScope = nil
        do {
            let games = try await GKTurnBasedMatch.loadMatches()
            guard readFence.accepts(token, actualIdentity: GameCenter.actualAccount) else { return }
            var loaded: [(Date, Item)] = []
            for game in games where game.participants.contains(where: { $0.player?.gamePlayerID == key }) {
                let data: Data? = try? await game.loadMatchData()
                guard readFence.accepts(token, actualIdentity: GameCenter.actualAccount) else { return }
                // Matches this version can't read are left alone.
                guard let data else { continue }
                // Checking a match builds its puzzle, so it happens off the main actor.
                let checked = await Task.detached(priority: .userInitiated) { () -> (FriendMatch, String?)? in
                    guard let match = try? FriendMatch.decode(data) else { return nil }
                    let text = match.hint.flatMap { hint in match.puzzle.puzzle().map { hint.text(for: $0) } }
                    return (match, text)
                }.value
                guard readFence.accepts(token, actualIdentity: GameCenter.actualAccount) else { return }
                guard let (match, hintText) = checked else { continue }
                let last = game.participants.compactMap(\.lastTurnDate).max() ?? .distantPast
                loaded.append((last, Item(game: game, match: match, scope: scope, hintText: hintText)))
            }
            guard readFence.accepts(token, actualIdentity: GameCenter.actualAccount) else { return }
            guard GameCenter.isCurrent(scope) else { return }
            items = loaded.sorted { $0.0 > $1.0 }.map(\.1)
            failed = false
            confirmedScope = scope
        } catch {
            guard readFence.accepts(token, actualIdentity: GameCenter.actualAccount),
                  GameCenter.isCurrent(scope) else { return }
            items = []; failed = true; confirmedScope = nil
        }
    }

    /// Starts a game with the explicitly chosen friend and originating account.
    func send(_ match: FriendMatch, to friend: GKPlayer, scope: SocialAccountScope) async -> Bool {
        guard GameCenter.isCurrent(scope), match.creator == scope.identity,
              friend.gamePlayerID != scope.identity,
              GameCenter.shared.friends.contains(where: { $0.gamePlayerID == friend.gamePlayerID }) else { return false }
        let recipient = friend.gamePlayerID
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        request.recipients = [friend]
        request.inviteMessage = match.sentNotice
        var created: GKTurnBasedMatch?
        do {
            let data = try match.encoded()
            let game = try await GKTurnBasedMatch.find(for: request)
            created = game
            guard owns(game, scope: scope) else { return false }
            let others = game.participants.filter { $0.player?.gamePlayerID != scope.identity }
            guard !others.isEmpty, others.allSatisfy({ $0.player == nil || $0.player?.gamePlayerID == recipient }) else {
                return false
            }
            // What the friend's phone, and so their wrist, is told.
            game.message = request.inviteMessage
            try await game.endTurn(withNextParticipants: others, turnTimeout: GKTurnTimeoutDefault, match: data)
            if GameCenter.isCurrent(scope) { await refresh() }
            return true
        } catch {
            // Cleanup is permitted only for the match created under the still-current owner.
            if let created, owns(created, scope: scope) {
                await quit(created, data: Data(), message: match.closeNotice(deliberate: false), scope: scope)
            }
            return false
        }
    }

    /// Answers the exact displayed match as its original account, never its replacement.
    func finish(_ item: Item, with match: FriendMatch) async -> Bool {
        let scope = item.scope
        var game = item.game
        guard owns(game, scope: scope), item.needsMe,
              match.id == item.match.id, match.creator == item.match.creator,
              match.mode == item.match.mode, match.puzzle == item.match.puzzle,
              match.responder == scope.identity, match.isFinished else { return false }
        // A game made in code still counts its recipient as invited until it's accepted.
        if game.participants.contains(where: {
            $0.player?.gamePlayerID == scope.identity && $0.status == .invited
        }) {
            guard let accepted = try? await game.acceptInvite(), owns(accepted, scope: scope) else { return false }
            game = accepted
        }
        guard owns(game, scope: scope), game.currentParticipant?.player?.gamePlayerID == scope.identity else { return false }
        for participant in game.participants {
            if let winner = match.winner {
                participant.matchOutcome = participant.player?.gamePlayerID == winner ? .won : .lost
            } else {
                participant.matchOutcome = .tied
            }
        }
        // Replaces the question, so the asker isn't shown their own words back.
        game.message = match.answeredNotice
        do {
            try await game.endMatchInTurn(withMatch: try match.encoded())
            if GameCenter.isCurrent(scope) { await refresh() }
            return true
        } catch {
            return false
        }
    }

    /// Takes a game off the original account's list.
    func discard(_ item: Item) async {
        guard owns(item.game, scope: item.scope) else { return }
        await quit(item.game, data: (try? item.match.encoded()) ?? Data(),
                   message: item.match.closeNotice(deliberate: true), scope: item.scope)
        if GameCenter.isCurrent(item.scope) { await refresh() }
    }

    private func owns(_ game: GKTurnBasedMatch, scope: SocialAccountScope) -> Bool {
        GameCenter.isCurrent(scope) && game.participants.contains { $0.player?.gamePlayerID == scope.identity }
    }

    private func quit(_ game: GKTurnBasedMatch, data: Data, message: String?, scope: SocialAccountScope) async {
        guard owns(game, scope: scope) else { return }
        let invited = game.participants.contains {
            $0.player?.gamePlayerID == scope.identity && $0.status == .invited
        }
        if invited {
            try? await game.declineInvite()
        } else if game.status != .ended {
            if game.currentParticipant?.player?.gamePlayerID == scope.identity {
                // Only my side quit, so a friend declining never reads as the sender withdrawing.
                for participant in game.participants where participant.matchOutcome == GKTurnBasedMatch.Outcome.none {
                    participant.matchOutcome = participant.player?.gamePlayerID == scope.identity ? .quit : .tied
                }
                game.message = message
                try? await game.endMatchInTurn(withMatch: data)
            } else {
                try? await game.participantQuitOutOfTurn(with: .quit)
            }
        }
        guard GameCenter.isCurrent(scope) else { return }
        try? await game.remove()
    }
}
