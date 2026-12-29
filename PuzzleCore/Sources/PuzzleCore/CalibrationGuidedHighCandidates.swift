import Foundation

/// Experimental proof-guided procedural search. The recipe changes the clue
/// topology, not the nominal difficulty or an artificial solve-length target.
/// Each mutation is replayable from the original seed and accepted only
/// after a completed proof; ordinary proof exhaustion never means Singular.
enum CalibrationGuidedHighCandidates {
    struct Found: Sendable {
        let puzzle: Puzzle
        let tested: Int
        let operations: Int
    }

    static func search(kind: PuzzleKind, seed: UInt64, singular: Bool,
                       maximumMutations: Int = 16, totalBudget: Int = 1_200_000) -> Found? {
        guard [.knightsTour, .skyscrapers, .magicSquare, .takuzu, .nonogram].contains(kind),
              (1...32).contains(maximumMutations), totalBudget > 0 else { return nil }
        let nominal: Difficulty = (kind == .knightsTour || (kind == .magicSquare && !singular)) ? .hard : .expert
        var current = PuzzleGenerator.generate(kind: kind, difficulty: nominal, seed: seed)
        var rng = SeededRandom(seed: Seeds.combine(seed, 0x475549444544))
        var remaining = totalBudget
        var currentRank = -1
        for ordinal in 0...maximumMutations {
            guard remaining > 0 else { return nil }
            let p: Puzzle
            if ordinal == 0 { p = current }
            else { guard let next = mutate(current, seed: Seeds.combine(seed, UInt64(ordinal)), rng: &rng) else { continue }; p = next }
            let rank: Int
            if singular {
                let proof = LogicalDifficultyCalibration.assessSingular(p, operationLimit: min(300_000,remaining))
                remaining -= proof.operations
                if proof.status == .certified, PuzzleValidator.validate(p).isValid {
                    return Found(puzzle: p, tested: ordinal+1, operations: totalBudget-remaining)
                }
                // Ordinary-complete and deeper-but-too-short proofs establish
                // uniqueness. A failed or exhausted board is never kept.
                if proof.status == .ordinaryAdequate, let band = proof.ordinaryBand,
                   let i = Difficulty.allCases.firstIndex(of: band) { rank = i }
                else if proof.status == .insufficientEndurance { rank = 5 }
                else { continue }
            } else {
                let proof = LogicalDifficultyCalibration.assess(p, operationLimit: min(LogicalDifficultyCalibration.maxOperations,remaining))
                remaining -= proof.proofOperations
                guard proof.status == .measured, let band = proof.provisionalBand,
                      let i = Difficulty.allCases.firstIndex(of: band) else { continue }
                if band == .expert, PuzzleValidator.validate(p).isValid {
                    return Found(puzzle: p, tested: ordinal+1, operations: totalBudget-remaining)
                }
                rank = i
            }
            // A deterministic, bounded random walk through valid clue sets.
            // Permit occasional simpler steps to avoid trapping the search
            // at a local peak. Never accept an uncertified unique assumption.
            if rank >= currentRank || rng.int(below: 5) == 0 {
                current = p; currentRank = rank
            }
        }
        return nil
    }

    private static func mutate(_ p: Puzzle, seed: UInt64, rng: inout SeededRandom) -> Puzzle? {
        var givens = p.givens, solution = p.solution, rows = p.rowClues, cols = p.columnClues
        if p.kind == .nonogram {
            // New procedural silhouette, with clues recomputed from the
            // mutated picture. No invisible solution marks are added.
            for cell in rng.shuffled(Array(solution.indices)).prefix(1+rng.int(below: 3)) {
                solution[cell] = 1-solution[cell]
            }
            let clues = Nonogram.clues(solution, n: p.size)
            rows = clues.0; cols = clues.1
        } else if p.kind == .skyscrapers && rng.int(below: 3) == 0 {
            let clues = Skyscrapers.clues(n: p.size, solution: solution)
            var currentClues = rows+cols
            let full = clues.rows+clues.cols
            let present = (0..<(4*p.size)).filter { currentClues[$0/2][$0%2] > 0 }
            let absent = (0..<(4*p.size)).filter { currentClues[$0/2][$0%2] == 0 }
            guard !present.isEmpty else { return nil }
            if rng.int(below: 3) != 0, !absent.isEmpty {
                let add = absent[rng.int(below: absent.count)]
                currentClues[add/2][add%2] = full[add/2][add%2]
            }
            let remove = present[rng.int(below: present.count)]
            currentClues[remove/2][remove%2] = 0
            rows = Array(currentClues.prefix(p.size)); cols = Array(currentClues.suffix(p.size))
        } else {
            let present = givens.indices.filter { givens[$0] != nil }
            let absent = givens.indices.filter { givens[$0] == nil }
            guard !present.isEmpty else { return nil }
            let count = min(present.count,1+rng.int(below: 3))
            let removals = rng.shuffled(present).prefix(count)
            let additions = rng.int(below: 3) == 0 ? max(0,count-1) : count
            for cell in rng.shuffled(absent).prefix(additions) { givens[cell] = solution[cell] }
            for cell in removals { givens[cell] = nil }
        }
        return Puzzle(kind: p.kind, difficulty: p.difficulty, seed: seed, size: p.size,
                      givens: givens, solution: solution, inequalities: p.inequalities,
                      rowClues: rows, columnClues: cols, layout: p.layout, cages: p.cages)
    }
}
