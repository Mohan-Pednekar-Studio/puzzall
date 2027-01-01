import Foundation
import PuzzleMechanics

/// A move in a puzzle played by moving pieces rather than filling cells: a peg jumping from
/// one hole to another, or the seeds of one pit being sown (`from == to`, the pit's cell).
public struct PuzzleMove: Codable, Hashable, Sendable {
    public let from: Int
    public let to: Int

    public init(from: Int, to: Int) {
        self.from = from
        self.to = to
    }
}

/// Rules shared by the move-based kinds (peg solitaire, the sowing games, the Tower of Hanoi
/// and water jugs).
public enum MoveRules {
    public static func result(of move: PuzzleMove, in p: Puzzle, entries: [Int?]) -> [Int?]? {
        guard let shared = SharedGeneration.neutralBoard(p) else { return nil }
        return PuzzleMechanics.MoveRules.result(of:.init(from:move.from,to:move.to), in:shared, entries:entries)
    }
    public static func legalMoves(in p: Puzzle, entries: [Int?]) -> [PuzzleMove] {
        guard let shared = SharedGeneration.neutralBoard(p) else { return [] }
        return PuzzleMechanics.MoveRules.legalMoves(in: shared, entries: entries).map { .init(from:$0.from,to:$0.to) }
    }
    public static func moveLimit(of p: Puzzle) -> Int? {
        guard let shared = SharedGeneration.neutralBoard(p) else { return nil }
        return PuzzleMechanics.MoveRules.moveLimit(of: shared)
    }
    public static func nextMove(in p: Puzzle, entries: [Int?], movesMade: Int) -> PuzzleMove? {
        guard let shared = SharedGeneration.neutralBoard(p) else { return nil }
        return PuzzleMechanics.MoveRules.nextMove(in: shared, entries: entries, movesMade: movesMade).map { .init(from:$0.from,to:$0.to) }
    }
}
