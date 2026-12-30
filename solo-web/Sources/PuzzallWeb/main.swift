import Foundation
import PuzzleCore
import JavaScriptKit

// A deliberately independent, local-only bridge. No wallet, accounts, daily/league,
// purchases, ads, native imports or network commands are present in this executable.
private let kinds = PuzzleKind.releasedKindsV1
private let namespace = "puzzall.web.solo.v1"
private let actionLimit = 10_000
private struct Recipe: Codable {
    let kind: PuzzleKind
    let difficulty: Difficulty
    let seed: String
}
private struct Save: Codable {
    let format: String
    var solved: Int
    var recipe: Recipe?
    var actions: [CanonicalBoardAction]
}
private struct Command: Decodable {
    let type: String
    var kind: PuzzleKind?
    var difficulty: Difficulty?
    var seed: String?
    var cell: Int?
    var to: Int?
    var value: Int?
    var cells: [Int]?
    var edge: MazeEdge?
    var points: [MazePoint]?
}
private struct CatalogItem: Encodable {
    let id: String
    let name: String
    let levels: [Difficulty]
    let rules: [String]
    let credit: String?
}
private struct Board: Encodable {
    let kind: String
    let kindName: String
    let difficulty: String
    let size: Int
    let entries: [Int?]
    let givens: [Int?]
    let notes: [[Int]]
    let symbols: [Int]
    let usesNumberPad: Bool
    let moveBased: Bool
    let layout: [Int]
    let inequalities: [Inequality]
    let cages: [Cage]
    let rowClues: [[Int]]
    let columnClues: [[Int]]
    let pieces: [[[Int]]]
    let target: [Int]
    let litCells: [Int]
    let legalMoves: [PuzzleMove]
    let mazeEdges: [MazeEdge]
    let conflicts: [Int]
    let completed: Bool
    let canUndo: Bool
    let magicConstant: Int?
    let movesLeft: Int?
    init(_ s: GameSession) {
        let p=s.puzzle
        kind=p.kind.rawValue; kindName=p.kind.displayName(regionCode:nil); difficulty=p.difficulty.rawValue
        size=p.size; entries=s.entries; givens=p.givens; notes=s.notes.map { $0.sorted() }; symbols=p.symbols
        usesNumberPad=p.kind.usesNumberPad; moveBased=p.kind.isMoveBased; layout=p.layout ?? []
        inequalities=p.inequalities; cages=p.cages ?? []; rowClues=p.rowClues; columnClues=p.columnClues
        pieces=p.shapePieces.map { $0.map { [$0.row,$0.column] } }
        // Same visible target clues as the existing shared web renderer (not the solution).
        switch p.kind {
        case .pegSolitaire: target=p.solution.firstIndex(of:1).map { [$0] } ?? []
        case .waterJugs: target=Array(p.solution.prefix(3))
        default: target=[]
        }
        litCells=Rules.litCells(in:p,entries:s.entries).sorted(); legalMoves=s.legalMoves
        mazeEdges=s.mazeEdges.sorted { ($0.from,$0.to) < ($1.from,$1.to) }; conflicts=s.conflicts.sorted()
        completed=s.completed; canUndo=s.canUndo; magicConstant=p.magicConstant; movesLeft=s.movesLeft
    }
}
private struct Reply: Encodable {
    let save: String
    let solved: Int
    let board: Board?
    let error: String?
}
nonisolated(unsafe) private var state: Save?
nonisolated(unsafe) private var game: GameSession?
private func json<T:Encodable>(_ value:T) -> String { (try? String(decoding:JSONEncoder().encode(value),as:UTF8.self)) ?? "{}" }
private func reply(_ error:String?=nil) -> String {
    guard let state else { return "{}" }
    return json(Reply(save:json(state),solved:state.solved,board:game.map(Board.init),error:error))
}
private func allowed(_ action: CanonicalBoardAction, for kind:PuzzleKind) -> Bool {
    switch action {
    case .set: return kind != .maze && !kind.isMoveBased
    case .paint: return [.nonogram,.shapeFit].contains(kind)
    case .mazeDraw,.mazeRemove: return kind == .maze
    case .note: return kind.usesNumberPad
    case .move: return kind.isMoveBased
    case .undo: return true
    default: return false // no paid help, competitive operations or provider commands
    }
}
private func reproduce(_ r:Recipe) -> Puzzle? {
    guard kinds.contains(r.kind), let seed=UInt64(r.seed), CalibratedPuzzleGenerator.supports(r.difficulty,for:r.kind),
          let puzzle=CalibratedPuzzleGenerator.replay(kind:r.kind,difficulty:r.difficulty,seed:seed),
          puzzle.seed==seed, PuzzleValidator.validate(puzzle).isValid else { return nil }
    return puzzle
}
@JS func soloNamespace() -> String { namespace }
@JS func soloCatalogue(_ region: String) -> String {
    let safeRegion: String? = region.utf8.count == 2 ? region : nil
    return json(kinds.map { CatalogItem(id:$0.rawValue,name:$0.displayName(regionCode:safeRegion),levels:CalibratedPuzzleGenerator.availableDifficulties(for:$0),rules:$0.rules,credit:$0.credit) })
}
@JS func soloRestore(_ saved:String) -> String {
    guard saved.utf8.count <= 2_000_000 else { return "{}" }
    if saved.isEmpty { state=Save(format:namespace,solved:0,recipe:nil,actions:[]);game=nil;return reply() }
    guard let decoded=try? JSONDecoder().decode(Save.self,from:Data(saved.utf8)),decoded.format==namespace,
          (0...1_000_000).contains(decoded.solved),decoded.actions.count<=actionLimit else { return "{}" }
    var restored:GameSession?
    if let recipe=decoded.recipe {
        guard let p=reproduce(recipe) else { return "{}" }
        var session=GameSession(puzzle:p)
        for action in decoded.actions {
            guard allowed(action,for:p.kind), let next=try? action.replay(on:session) else { return "{}" }
            session=next
        }
        restored=session
    } else if !decoded.actions.isEmpty { return "{}" }
    state=decoded;game=restored;return reply()
}
@JS func soloCommand(_ raw:String) -> String {
    guard var next=state,raw.utf8.count<=100_000,let c=try? JSONDecoder().decode(Command.self,from:Data(raw.utf8)) else { return "{}" }
    if c.type=="start" {
        guard let kind=c.kind,kinds.contains(kind),let level=c.difficulty,CalibratedPuzzleGenerator.supports(level,for:kind),let seed=c.seed.flatMap({ UInt64($0) }),
              let puzzle=CalibratedPuzzleGenerator.generate(kind:kind,difficulty:level,seed:seed),PuzzleValidator.validate(puzzle).isValid else { return reply("No puzzle available at this level. Try again.") }
        next.recipe=Recipe(kind:kind,difficulty:level,seed:String(puzzle.seed));next.actions=[]
        state=next;game=GameSession(puzzle:puzzle);return reply()
    }
    guard let original=game else { return reply("Choose a puzzle first.") }
    if c.type=="restart" && !original.completed { next.actions=[];state=next;game=GameSession(puzzle:original.puzzle);return reply() }
    guard next.actions.count<actionLimit,!original.completed else { return reply("This puzzle cannot accept more moves.") }
    let action:CanonicalBoardAction?
    switch c.type {
    case "set": action=c.cell.map { .set(cell:$0,value:c.value) }
    case "note": if let cell=c.cell,let value=c.value { action = .note(cell:cell,value:value) } else { action=nil }
    case "paint": action=c.cells.map { .paint(cells:$0,value:c.value) }
    case "mazeDraw": action=c.cells.map { .mazeDraw(cells:$0) }
    case "mazeStroke": action=c.points.map { .mazeDraw(cells:MazePath.trace($0,in:original.puzzle)) }
    case "mazeRemove": action=c.edge.map { .mazeRemove($0) }
    case "move": if let from=c.cell,let to=c.to { action = .move(PuzzleMove(from:from,to:to)) } else { action=nil }
    case "undo": action = .undo
    default: action=nil
    }
    guard let action,allowed(action,for:original.puzzle.kind),let updated=try? action.replay(on:original) else { return reply("That move is unavailable.") }
    next.actions.append(action)
    if updated.completed { next.solved=min(1_000_000,next.solved+1) }
    guard json(next).utf8.count <= 2_000_000 else { return reply("This puzzle has reached its local save limit.") }
    game=updated;state=next;return reply()
}
