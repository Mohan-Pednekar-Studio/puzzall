import Foundation
#if !os(WASI)
import Dispatch
#endif

/// A shadow selection primitive, not a production generator version. A
/// candidate provider must be deterministic, bounded for a supplied seed and
/// safe to call from several threads at once (`width: 1` keeps it on one).
/// Proof evidence, not the provider's legacy difficulty parameter, selects a
/// board. No fallback relabels an uncertified board as a requested tier.
enum CertifiedCandidateSearch {
    struct Candidate: Hashable, Sendable {
        let reproductionSeed: UInt64
        let board: Puzzle
        let evidence: LogicalDifficultyCalibration.Evidence

        /// The board and actual game rules do not change; only the versioned
        /// public band and reproducible identity are assigned. This method is
        /// not called by any live selector until qualification is approved.
        func materialized(source: CalibratedPuzzleRecipe.Source) -> Puzzle? {
            guard evidence.status == .measured, let actual = evidence.provisionalBand else { return nil }
            let recipe = CalibratedPuzzleRecipe(source: source, sourceDifficulty: board.difficulty,
                                               sourceSeed: board.seed)
            return Puzzle(kind: board.kind, difficulty: actual, seed: reproductionSeed,
                          size: board.size, givens: board.givens, solution: board.solution,
                          inequalities: board.inequalities, rowClues: board.rowClues,
                          columnClues: board.columnClues, layout: board.layout, cages: board.cages,
                          calibratedRecipe: recipe)
        }
    }

    static func search(kind: PuzzleKind, requested: Difficulty, seed: UInt64,
                       maximumCandidates: Int = 32,
                       width: Int = parallelWidth,
                       candidate: (UInt64) -> Puzzle?) -> Candidate? {
        guard (1...32).contains(maximumCandidates) else { return nil }
        func evaluate(_ i: Int) -> Candidate? {
            // The first seed is literal so an accepted reproductionSeed replays
            // the same board immediately. Retry seeds are derived from the
            // original requested seed and attempt ordinal deterministically.
            let attemptSeed = i == 0 ? seed : Seeds.combine(0x4345525449464945, seed, UInt64(i))
            guard let board = candidate(attemptSeed), board.kind == kind else { return nil }
            let evidence = LogicalDifficultyCalibration.assess(board)
            guard evidence.status == .measured, evidence.family == kind, evidence.provisionalBand == requested,
                  PuzzleValidator.validate(board).isValid else { return nil }
            return Candidate(reproductionSeed: attemptSeed, board: board, evidence: evidence)
        }
        // Most searches accept the first candidate, so try it alone. After a
        // miss, assess a batch per core and keep the lowest ordinal that
        // passes: the same board a one-by-one search would have accepted.
        if let found = evaluate(0) { return found }
        var next = 1
        while next < maximumCandidates {
            let batch = next..<min(next + max(width, 1), maximumCandidates)
            if let found = firstPassing(batch, evaluate) { return found }
            next = batch.upperBound
        }
        return nil
    }

    #if os(WASI)
    // The web engine has a single thread.
    static var parallelWidth: Int { 1 }
    private static func firstPassing(_ batch: Range<Int>, _ evaluate: (Int) -> Candidate?) -> Candidate? {
        for i in batch { if let found = evaluate(i) { return found } }
        return nil
    }
    #else
    static var parallelWidth: Int { ProcessInfo.processInfo.activeProcessorCount }
    private final class Results: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var passing: [Int: Candidate] = [:]
        func store(_ candidate: Candidate?, at i: Int) {
            lock.lock(); defer { lock.unlock() }
            passing[i] = candidate
        }
    }
    private static func firstPassing(_ batch: Range<Int>, _ evaluate: (Int) -> Candidate?) -> Candidate? {
        let results = Results()
        DispatchQueue.concurrentPerform(iterations: batch.count) { offset in
            results.store(evaluate(batch.lowerBound + offset), at: offset)
        }
        return results.passing.min { $0.key < $1.key }?.value
    }
    #endif
}
