import Foundation
import PuzzleCore
import JavaScriptKit

var webTutorialsAvailable: Bool {
    #if PENTASTELLAR_INTERNAL_PUZZLES
    true
    #else
    TutorialReleasePolicy.publicEnabled
    #endif
}

/// Opaque, browser-ephemeral practice transcript; never put it in WebSave or a real session.
private struct WebTutorialState: Codable, Equatable {
    let starter: Bool
    let kind: PuzzleKind
    let seed: UInt64
    var actions: [CanonicalBoardAction]

    func practice(player: UInt64) -> TutorialPractice? {
        guard webSoloKinds.contains(kind), actions.count <= TutorialCompletionProof.maximumActions,
              !starter || (kind == .latinSquare && seed == player) else { return nil }
        var lesson = starter ? TutorialPractice.initial(playerSeed: player) : TutorialPractice(puzzle:
            PuzzleGenerator.generate(kind: kind, difficulty: .beginner, seed: seed, version: 1))
        for action in actions { guard lesson.apply(action) else { return nil } }
        return lesson
    }
}

private struct WebTutorialRequest: Decodable {
    let type: String
    var starter: Bool? = nil
    var kind: PuzzleKind? = nil
    var seed: String? = nil
    var cell: Int? = nil
    var cells: [Int]? = nil
    var value: Int? = nil
    var to: Int? = nil
    var mazePoints: [MazePoint]? = nil
    var mazeEdge: MazeEdge? = nil

    func action(for lesson: TutorialPractice) -> CanonicalBoardAction? {
        let session = lesson.session
        switch type {
        case "set": return cell.map { .set(cell: $0, value: value) }
        case "note": if let cell, let value { return .note(cell: cell, value: value) }
        case "paint": return cells.map { .paint(cells: $0, value: value) }
        case "move": if let cell, let to { return .move(PuzzleMove(from: cell, to: to)) }
        case "undo": return .undo
        case "hint": return lesson.hintDepth == .look && lesson.hint != nil ? .deepenHint : .hint
        case "check": return .check
        case "fix": return .takeBackMistakes
        case "mazeStroke":
            if let mazePoints, mazePoints.count <= 8192 { return .mazeDraw(cells: MazePath.trace(mazePoints, in: session.puzzle)) }
        case "mazeTap":
            if let point = mazePoints?.first, let edge = MazePath.edge(at: point, drawn: session.mazeEdges, in: session.puzzle) { return .mazeRemove(edge) }
        case "mazeDraw": return cells.map { .mazeDraw(cells: $0) }
        case "mazeRemove": return mazeEdge.map { .mazeRemove($0) }
        default: break
        }
        return nil
    }
}

// Cache only an exact, already-replayed practice transcript; the account seed is rechecked.
nonisolated(unsafe) private var tutorialCache: (WebTutorialState, TutorialPractice)?

private struct WebTutorialReply: Encodable {
    let practice: String
    let board: String
    let starter: Bool
    let freePhotons: Int
    let usedHint: Bool
    let usedCheck: Bool
    let madeMove: Bool
    let canDeepen: Bool
    let complete: Bool
    let checkOpen: Bool
    let currentMistakes: Int
    let initialClaimed: Bool
    let proof: TutorialCompletionProof?
}

/// The real save is read for account seed/eligibility only. No write happens through this export.
/// The normal verified command owns all real reward mutations; it replays the starter proof.
@JS func webTutorialCommand(_ saved: String, _ practice: String, _ command: String, _ timestamp: Double) -> String {
    guard webTutorialsAvailable, timestamp.isFinite, timestamp >= 0, timestamp < 4102444800,
          practice.utf8.count <= 2_000_000, command.utf8.count <= 2_000_000,
          let actual = try? JSONDecoder().decode(WebSave.self, from: Data(saved.utf8)),
          actual.schema == 1, actual.brand == "pentastellar", actual.session?.completed != false,
          actual.mode != "practice", actual.pendingAd == nil,
          let player = actual.daily?.player, player != 0,
          let request = try? JSONDecoder().decode(WebTutorialRequest.self, from: Data(command.utf8)) else { return "{}" }
    let now = Date(timeIntervalSince1970: timestamp)
    var state: WebTutorialState
    if request.type == "start" {
        let starter = request.starter == true
        guard let kind = starter ? PuzzleKind.latinSquare : request.kind,
              webSoloKinds.contains(kind), let seed = starter ? player : request.seed.flatMap({ UInt64($0) }), seed != 0 else { return "{}" }
        state = WebTutorialState(starter: starter, kind: kind, seed: seed, actions: [])
    } else {
        guard let decoded = try? JSONDecoder().decode(WebTutorialState.self, from: Data(practice.utf8)) else { return "{}" }
        state = decoded
    }
    guard !state.starter || (state.kind == .latinSquare && state.seed == player) else { return "{}" }
    var lesson: TutorialPractice
    if let cache = tutorialCache, cache.0 == state { lesson = cache.1 }
    else if let generated = state.practice(player: player) { lesson = generated }
    else { return "{}" }
    if request.type != "start", state.actions.count < TutorialCompletionProof.maximumActions,
       let action = request.action(for: lesson), lesson.apply(action) { state.actions.append(action) }
    tutorialCache = (state, lesson)
    // Only a temporary presentation model. It has no real history or wallet and is never saved.
    let temporary = WebSave(bank: TokenBank(since: now), session: lesson.session, regionCode: actual.regionCode)
    let board = reply(temporary, now: now, hint: lesson.hint, depth: lesson.hintDepth, tutorialPreview: true)
    guard board != "{}", let serialized = try? encode(state) else { return "{}" }
    return (try? encode(WebTutorialReply(practice: serialized, board: board, starter: state.starter,
        freePhotons: lesson.freePhotons, usedHint: lesson.usedHint, usedCheck: lesson.usedCheck,
        madeMove: lesson.madeMove, canDeepen: lesson.hint != nil && lesson.hintDepth == .look,
        complete: lesson.isComplete, checkOpen: lesson.session.checkIsOpen, currentMistakes: lesson.currentCheckFinding?.count ?? 0, initialClaimed: actual.initialTutorialClaimed == true,
        proof: state.starter ? lesson.completionProof : nil))) ?? "{}"
}
