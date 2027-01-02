import GameKit
import PuzzallKit
import SwiftUI

/// Answers the Watch about friends' hint requests and challenges. Every answer goes through the same checks as the
/// one sent from this screen, and only for the account signed in now.
@MainActor
enum WatchFriendHints {
    static func reply(to ask: WatchHintAsk) async -> WatchHintReply {
        guard await signedIn() else { return .signedOut }
        guard await load() else { return .failed }
        guard let scope = TurnMatches.shared.confirmedScope else { return .failed }
        switch ask {
        case .list, .waiting:
            var requests: [WatchHintRequest] = []
            for item in waiting.prefix(WatchHintLink.maxRequests) {
                guard let puzzle = await puzzle(of: item), GameCenter.isCurrent(item.scope) else { continue }
                requests.append(WatchHintRequest(
                    id: item.id, friend: item.opponentName,
                    title: "\(item.match.puzzle.difficulty.displayName) \(item.match.puzzle.kind.displayName)", puzzle: puzzle))
            }
            // An account switch while puzzles were built leaves nothing to send.
            guard GameCenter.isCurrent(scope) else { return .failed }
            guard ask == .waiting else { return .requests(requests) }
            let challenges = TurnMatches.shared.items
                .filter { $0.needsMe && $0.match.isChallenge(for: $0.scope.identity) }
                .map { WatchChallenge(
                    id: $0.id, friend: $0.opponentName,
                    title: "\($0.match.puzzle.difficulty.displayName) \($0.match.puzzle.kind.displayName)") }
            return .waiting(requests, challenges: WatchChallenge.rows(challenges))
        case .board(let id):
            guard let item = waiting.first(where: { $0.id == id }), let puzzle = await puzzle(of: item),
                  GameCenter.isCurrent(item.scope) else { return .gone }
            guard let picture = picture(of: item.match, puzzle: puzzle) else { return .failed }
            return .board(picture)
        case .answer(let id, let hint):
            guard let item = waiting.first(where: { $0.id == id }) else { return .gone }
            var answered = item.match
            guard (try? answered.answer(hint, by: item.scope.identity)) != nil else { return .failed }
            return await TurnMatches.shared.finish(item, with: answered) ? .sent : .failed
        }
    }

    private static var waiting: [TurnMatches.Item] {
        TurnMatches.shared.items.filter { $0.needsMe && $0.match.mode == .help && !$0.match.isFinished }
    }

    private static func signedIn() async -> Bool {
        GameCenter.shared.authenticate()
        for _ in 0..<32 {
            if GameCenter.shared.isSignedIn, GameCenter.actualAccount != nil { return true }
            try? await Task.sleep(for: .milliseconds(250))
        }
        return false
    }

    /// A read that another one overtook confirms nothing, so it is tried again.
    private static func load() async -> Bool {
        for _ in 0..<3 {
            await TurnMatches.shared.refresh()
            if let scope = TurnMatches.shared.confirmedScope, GameCenter.isCurrent(scope) { return true }
            try? await Task.sleep(for: .seconds(1))
        }
        return false
    }

    /// Building a puzzle takes a while, so it happens off the main actor.
    private static func puzzle(of item: TurnMatches.Item) async -> Puzzle? {
        let shared = item.match.puzzle
        return await Task.detached(priority: .userInitiated) { shared.puzzle() }.value
    }

    /// The app's own board, drawn small enough for one Watch message.
    private static func picture(of match: FriendMatch, puzzle: Puzzle) -> Data? {
        guard let session = match.askerSession(puzzle) else { return nil }
        let board = PuzzleBoard(session: session, conflicts: session.conflicts)
            .frame(width: 320, height: 320)
            .background(Color.black)
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: board)
        renderer.scale = 1
        guard let image = renderer.uiImage else { return nil }
        // Base64 adds a third on the way. A dense board is sent rougher rather than not at all.
        for quality in [0.7, 0.5, 0.35, 0.2] {
            if let data = image.jpegData(compressionQuality: quality),
               data.count <= WatchHintLink.maxBytes * 7 / 10 { return data }
        }
        return nil
    }
}
