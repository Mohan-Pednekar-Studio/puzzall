import Foundation
import PuzzleMechanics

/// Product model adapter for the one versioned neutral calibration profile.
/// No independently maintained difficulty table or candidate search lives here.
public enum CalibratedPuzzleGenerator {
    public static let version = PuzzleMechanics.CalibratedPuzzleGenerator.version

    private static func neutralKind(_ kind: PuzzleKind) -> PuzzleMechanics.PuzzleKind {
        guard let shared = SharedGeneration.kind(kind) else {
            preconditionFailure("Product family is missing from the neutral engine")
        }
        return shared
    }

    public static func availableDifficulties(for kind: PuzzleKind) -> [Difficulty] {
        PuzzleMechanics.CalibratedPuzzleGenerator.availableDifficulties(for: neutralKind(kind)).map {
            guard let band = Difficulty(rawValue: $0.rawValue) else {
                preconditionFailure("Unknown neutral band")
            }
            return band
        }
    }

    public static func supports(_ difficulty: Difficulty, for kind: PuzzleKind) -> Bool {
        PuzzleMechanics.CalibratedPuzzleGenerator.supports(SharedGeneration.band(difficulty), for: neutralKind(kind))
    }

    /// A generation miss is reported rather than silently accepting a
    /// differently qualified board. Existing accepted seeds remain stable.
    public static func generate(kind: PuzzleKind, difficulty: Difficulty, seed: UInt64) -> Puzzle? {
        PuzzleMechanics.CalibratedPuzzleGenerator.generate(
            kind: neutralKind(kind), difficulty: SharedGeneration.band(difficulty), seed: seed
        ).map(SharedGeneration.materialize)
    }

    /// Existing bounded offline prewarming; never performs extra work on the
    /// interactive route or independently changes the neutral recipe.
    public static func prepare(kind: PuzzleKind, difficulty: Difficulty, seed: UInt64) -> Puzzle? {
        PuzzleMechanics.CalibratedPuzzleGenerator.prepare(
            kind: neutralKind(kind), difficulty: SharedGeneration.band(difficulty), seed: seed
        ).map(SharedGeneration.materialize)
    }

    /// Replay exactly the accepted seed with no silent substitution.
    public static func replay(kind: PuzzleKind, difficulty: Difficulty, seed: UInt64) -> Puzzle? {
        PuzzleMechanics.CalibratedPuzzleGenerator.replay(
            kind: neutralKind(kind), difficulty: SharedGeneration.band(difficulty), seed: seed
        ).map(SharedGeneration.materialize)
    }
}
