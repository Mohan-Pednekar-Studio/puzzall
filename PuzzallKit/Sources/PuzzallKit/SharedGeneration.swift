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

    static func materialize(_ board: PuzzleMechanics.Puzzle) -> Puzzle {
        do {
            return try JSONDecoder().decode(Puzzle.self, from: JSONEncoder().encode(board))
        } catch {
            preconditionFailure("Incompatible neutral puzzle model: \(error)")
        }
    }
}
