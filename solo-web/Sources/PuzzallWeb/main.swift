import Foundation
import PuzzleCore
import JavaScriptKit

// A deliberately independent, local-only bridge. No wallet, accounts, daily/league,
// purchases, ads, native imports or network commands are present in this executable.
private let kinds = PuzzleKind.releasedKindsV1
private let namespace = "puzzall.web.solo.v1"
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
nonisolated(unsafe) private var state: LocalSoloProgress?
private func json<T:Encodable>(_ value:T) -> String { (try? String(decoding:JSONEncoder().encode(value),as:UTF8.self)) ?? "{}" }
private func reply(_ error:String?=nil) -> String {
    guard let state,let encoded=try? state.encoded() else { return "{}" }
    return json(Reply(save:String(decoding:encoded,as:UTF8.self),solved:state.solved,board:state.session.map(Board.init),error:error))
}
@JS func soloNamespace() -> String { namespace }
@JS func soloCatalogue(_ region: String) -> String {
    let safeRegion: String? = region.utf8.count == 2 ? region : nil
    return json(kinds.map { CatalogItem(id:$0.rawValue,name:$0.displayName(regionCode:safeRegion),levels:CalibratedPuzzleGenerator.availableDifficulties(for:$0),rules:$0.rules,credit:$0.credit) })
}
@JS func soloRestore(_ saved:String) -> String {
    guard saved.utf8.count <= LocalSoloProgress.byteLimit else { return "{}" }
    let restored:LocalSoloProgress?
    if saved.isEmpty { restored=try? LocalSoloProgress(namespace:namespace) }
    else { restored=try? LocalSoloProgress.restore(Data(saved.utf8),namespace:namespace) }
    guard let restored else { return "{}" }
    state=restored;return reply()
}
@JS func soloCommand(_ raw:String) -> String {
    guard var next=state,raw.utf8.count<=100_000,let c=try? JSONDecoder().decode(Command.self,from:Data(raw.utf8)) else { return "{}" }
    if c.type=="start" {
        guard let kind=c.kind,let level=c.difficulty,let seed=c.seed.flatMap({ UInt64($0) }),
              (try? next.start(kind:kind,difficulty:level,seed:seed)) != nil else { return reply("No puzzle available at this level. Try again.") }
        state=next;return reply()
    }
    guard let original=next.session else { return reply("Choose a puzzle first.") }
    if c.type=="restart" {
        guard (try? next.restart()) != nil else { return reply("Restart unavailable.") }
        state=next;return reply()
    }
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
    guard let action else { return reply("That move is unavailable.") }
    do { try next.apply(action);state=next;return reply() }
    catch LocalSoloProgress.Failure.limitReached { return reply("This puzzle has reached its local save limit.") }
    catch { return reply("That move is unavailable.") }
}
