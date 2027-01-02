import Foundation
import PuzzleMechanics

/// Product adapter: maps stable local save model IDs to the neutral engine.
/// The native and WASM builds consume the same generator; internal preview
/// families not yet present in the neutral engine retain their existing path.
enum SharedGeneration {
    static func kind(_ kind: PuzzleKind) -> PuzzleMechanics.PuzzleKind? {
        if kind == .mineLogic { return nil }  // Existing non-released preview only.
        guard let shared = PuzzleMechanics.PuzzleKind(rawValue: kind.rawValue) else {
            preconditionFailure("Product family lacks a neutral engine implementation")
        }
        return shared
    }

    static func band(_ band: Difficulty) -> PuzzleMechanics.Difficulty {
        guard let shared = PuzzleMechanics.Difficulty(rawValue: band.rawValue) else {
            preconditionFailure("Unsupported shared difficulty identifier")
        }
        return shared
    }

    /// Rebuild the neutral immutable shape directly. Only the small recipe
    /// provenance is decoded to preserve even malformed historical versions;
    /// arrays share Swift's copy-on-write storage. No per-cell JSON roundtrip.
    /// Per-cell outcome consumes only immutable values and the kind. Avoid
    /// decoding recipe metadata for each cell in progress or Check.
    static func neutralCellBoard(_ board: Puzzle) -> PuzzleMechanics.Puzzle? {
        guard let sharedKind = kind(board.kind) else { return nil }
        return PuzzleMechanics.Puzzle(kind:sharedKind,difficulty:band(board.difficulty),seed:board.seed,size:board.size,
            givens:board.givens,solution:board.solution)
    }

    static func neutralBoard(_ board: Puzzle) -> PuzzleMechanics.Puzzle? {
        guard let sharedKind = kind(board.kind) else { return nil }
        let recipe: PuzzleMechanics.CalibratedPuzzleRecipe?
        if let localRecipe = board.calibratedRecipe {
            do {
                recipe = try JSONDecoder().decode(PuzzleMechanics.CalibratedPuzzleRecipe.self, from: JSONEncoder().encode(localRecipe))
            } catch { preconditionFailure("Incompatible neutral recipe: \(error)") }
        } else { recipe = nil }
        return PuzzleMechanics.Puzzle(kind:sharedKind,difficulty:band(board.difficulty),seed:board.seed,size:board.size,
            givens:board.givens,solution:board.solution,
            inequalities:board.inequalities.map { .init(less:$0.less,greater:$0.greater) },
            rowClues:board.rowClues,columnClues:board.columnClues,layout:board.layout,
            cages:board.cages.map { cages in cages.map { cage in
                guard let op = PuzzleMechanics.Cage.Operation(rawValue:cage.operation.rawValue) else {
                    preconditionFailure("Unknown neutral cage operation")
                }
                return .init(cells:cage.cells,target:cage.target,operation:op)
            }},calibratedRecipe:recipe)
    }

    static func materialize(_ board: PuzzleMechanics.Puzzle) -> Puzzle {
        do {
            return try JSONDecoder().decode(Puzzle.self, from: JSONEncoder().encode(board))
        } catch {
            preconditionFailure("Incompatible neutral puzzle model: \(error)")
        }
    }
}
