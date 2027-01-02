import Foundation
import PuzzleMechanics

/// Experimental exclusive challenge preparation. Only the currently
/// independently demonstrated deep-proof family is considered. No stored
/// board, fixed seed, normal difficulty case or interactive attempt fallback.
/// This preparation belongs on a prewarming worker, never the UI thread.
public enum CalibratedSingularGenerator {
    public static let version = 2
    static let demonstratedFamilies: [PuzzleKind] = [.nonogram]

    /// Bounded root-seed search; each candidate's guided search has its own
    /// fixed mutation and operation budget. An unavailable result is not an
    /// admitted challenge and cannot be substituted with an ordinary Cosmic.
    public static func prepare(seed: UInt64, maximumRoots: Int = 32) -> Puzzle? {
        PuzzleMechanics.CalibratedSingularGenerator.prepare(seed: seed, maximumRoots: maximumRoots)
            .map(SharedGeneration.materialize)
    }

    /// Exact accepted root seed replay; no advancement on failure. The
    /// exclusive route is identified separately by its versioned provenance.
    public static func replay(kind: PuzzleKind, seed: UInt64) -> Puzzle? {
        guard let shared = SharedGeneration.kind(kind) else { return nil }
        return PuzzleMechanics.CalibratedSingularGenerator.replay(kind: shared, seed: seed)
            .map(SharedGeneration.materialize)
    }
}
