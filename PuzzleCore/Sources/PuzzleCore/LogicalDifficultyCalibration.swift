import Foundation

/// Versioned, *shadow-only* reasoning evidence. The requested generation tier,
/// duration, board size, solve length and reference score never select a band.
/// This is an engineering calibration model, not an empirical human rating.
public enum LogicalDifficultyCalibration {
    public static let version = 1

    public enum Status: String, Codable, Hashable, Sendable {
        case measured, notInstrumented, outsideProofBudget, invalidBoard
    }

    public struct Evidence: Codable, Hashable, Sendable {
        public let version: Int
        public let family: PuzzleKind
        public let status: Status
        /// Provisional band of the weakest adequate reference strategy; never
        /// a production eligibility decision. nil means there is no certificate.
        public let provisionalBand: Difficulty?
        /// Direct/combined strategies have depth zero; contradiction nesting 1…3.
        public let contradictionDepth: Int?
        /// Top-level alternative eliminations, not speculative search nodes.
        public let provedAlternatives: Int
        public let decisiveCells: Int
        /// Work is reported independently. It has no weight in the band.
        public let emptyCells: Int
        public let proofOperations: Int
    }

    /// Fixed operation limits make both success and failure reproducible across
    /// devices, independent of CPU timing. No insufficient proof is promoted.
    static let maxOperations = 60_000

    public static func assess(_ puzzle: Puzzle) -> Evidence {
        assess(puzzle, operationLimit: maxOperations)
    }

    static func assess(_ p: Puzzle, operationLimit: Int) -> Evidence {
        let empties = p.givens.filter { $0 == nil }.count
        func result(_ status: Status, band: Difficulty? = nil, depth: Int? = nil,
                    trace: Trace = .init(), operations: Int = 0) -> Evidence {
            .init(version: version, family: p.kind, status: status, provisionalBand: band,
                  contradictionDepth: depth, provedAlternatives: trace.alternatives,
                  decisiveCells: trace.cells.count, emptyCells: empties, proofOperations: operations)
        }
        // Assess only supported, well-formed number domains. The remaining
        // families must get actual rule proof adapters, not fabricated caps.
        guard instrumentedFamilies.contains(p.kind) else { return result(.notInstrumented) }
        guard p.size > 0, p.size <= 9, p.givens.count == p.size * p.size,
              p.givens.allSatisfy({ $0.map { (1...p.size).contains($0) } ?? true }),
              let model = Model(p) else {
            return result(.invalidBoard)
        }
        // Validate the supplied completed board and givens independently of
        // its nominal tier. Do not invoke a generator's tier-specific logic
        // gate or unbounded search here: completing a sound deduction proof
        // itself establishes uniqueness. The reference grid is never an oracle.
        guard p.solution.count == p.givens.count,
              p.solution.allSatisfy({ (1...p.size).contains($0) }),
              p.givens.indices.allSatisfy({ i in p.givens[i].map { $0 == p.solution[i] } ?? true }),
              model.check(p.solution) else { return result(.invalidBoard) }
        // Re-run each stronger solver from the original givens. A stronger
        // deduction never makes a board easier merely by being tried first.
        var budget = max(0, operationLimit)
        let initial = LatinCSP.masks(n: p.size, grid: p.givens.map { $0 ?? 0 })
        for level in 0...4 {
            var work = initial, trace = Trace()
            let outcome = solve(&work, model: model, combined: level >= 1,
                                depth: max(0, level - 1), budget: &budget, trace: &trace)
            let used = max(0, operationLimit) - budget
            switch outcome {
            case .solved:
                return result(.measured, band: Difficulty.allCases[level], depth: max(0, level - 1),
                              trace: trace, operations: used)
            case .contradiction: return result(.invalidBoard, operations: used)
            case .exhausted: return result(.outsideProofBudget, operations: used)
            case .stalled: continue
            }
        }
        return result(.outsideProofBudget, operations: max(0, operationLimit) - budget)
    }

    /// Deliberately explicit; expanding the catalogue requires a sound adapter
    /// and procedural regression anchors for that family.
    public static let instrumentedFamilies: Set<PuzzleKind> = [
        .sudoku, .latinSquare, .futoshiki, .kropki, .jigsawSudoku, .skyscrapers, .sumCages, .cageMath,
    ]

    private enum Outcome: Equatable { case solved, contradiction, exhausted, stalled }
    private struct Trace {
        var alternatives = 0
        var cells: Set<Int> = []
    }

    private struct Model {
        let n: Int
        let units: [[Int]]
        let directRule: LatinCSP.Rule
        let combinedRule: LatinCSP.Rule
        let check: ([Int]) -> Bool

        init?(_ p: Puzzle) {
            n = p.size
            let n = p.size
            let noRule: LatinCSP.Rule = { _ in true }
            switch p.kind {
            case .sudoku:
                guard n == 9 else { return nil }
                units = Sudoku.units
                directRule = noRule; combinedRule = noRule
                check = Sudoku.isValidSolution
            case .latinSquare:
                units = LatinCSP.lines(n)
                directRule = noRule; combinedRule = noRule
                check = { LatinCSP.isLatin(n: n, $0) }
            case .futoshiki:
                guard p.inequalities.allSatisfy({ (0..<(n*n)).contains($0.less) && (0..<(n*n)).contains($0.greater) }) else { return nil }
                units = LatinCSP.lines(n)
                let pairs = p.inequalities.map { ($0.less, $0.greater) }
                directRule = Self.pairs(n: n, pairs: pairs, direct: true, accepts: { _, x, y in x < y })
                combinedRule = Self.pairs(n: n, pairs: pairs, direct: false, accepts: { _, x, y in x < y })
                check = { Futoshiki.isValidSolution(n: n, $0, inequalities: p.inequalities) }
            case .kropki:
                guard let layout = p.layout, layout.count == n*n else { return nil }
                units = LatinCSP.lines(n)
                let edges = Kropki.pairs(n: n, layout: layout)
                let pairs = edges.map { ($0.a, $0.b) }
                directRule = Self.pairs(n: n, pairs: pairs, direct: true, accepts: { i, x, y in x != y && Kropki.dot(x, y) == edges[i].dot })
                combinedRule = Self.pairs(n: n, pairs: pairs, direct: false, accepts: { i, x, y in x != y && Kropki.dot(x, y) == edges[i].dot })
                check = { Kropki.isValidSolution(n: n, $0, layout: layout) }
            case .jigsawSudoku:
                guard let layout = p.layout, layout.count == n*n, Regions.isJigsaw(n: n, layout: layout) else { return nil }
                units = JigsawSudoku.units(n: n, layout: layout)
                directRule = noRule; combinedRule = noRule
                check = { JigsawSudoku.isValidSolution(n: n, $0, layout: layout) }
            case .skyscrapers:
                guard p.rowClues.count == n, p.columnClues.count == n,
                      (p.rowClues + p.columnClues).allSatisfy({ $0.count == 2 && $0.allSatisfy { (0...n).contains($0) } }) else { return nil }
                units = LatinCSP.lines(n)
                directRule = Self.towerRule(n: n, rows: p.rowClues, cols: p.columnClues, unresolvedLimit: 1)
                combinedRule = Self.towerRule(n: n, rows: p.rowClues, cols: p.columnClues, unresolvedLimit: 3)
                check = { Skyscrapers.isValidSolution(n: n, $0, rows: p.rowClues, cols: p.columnClues) }
            case .sumCages, .cageMath:
                guard let cages = p.cages, SumCages.coversGrid(n: n, cages: cages),
                      cages.allSatisfy({ !$0.cells.isEmpty && $0.cells.count <= 5 && $0.target > 0 }) else { return nil }
                let distinct = p.kind == .sumCages
                if distinct && n != 6 && n != 9 { return nil }
                units = distinct ? SumCages.units(n) : LatinCSP.lines(n)
                directRule = Self.cageRule(n: n, cages: cages, distinct: distinct, unresolvedLimit: 1)
                combinedRule = Self.cageRule(n: n, cages: cages, distinct: distinct, unresolvedLimit: 3)
                if distinct { check = { SumCages.isValidSolution(n: n, $0, cages: cages) } }
                else { check = { CageMath.isValidSolution(n: n, $0, cages: cages) } }
            default: return nil
            }
        }

        /// Elementary clue extremes, then only small (one or three unknown)
        /// line intersections. Enumerating an unrestricted 7! permutation set
        /// is not silently called Solar; the model stalls unless adequate.
        static func towerRule(n: Int, rows: [[Int]], cols: [[Int]], unresolvedLimit: Int) -> LatinCSP.Rule {
            { masks in
                let lines = LatinCSP.lines(n)
                let clues = rows + cols
                var limited = clues
                for (index, line) in lines.enumerated() {
                    for (cells, clue) in [(line, clues[index][0]), (Array(line.reversed()), clues[index][1])] {
                        if clue == 1 { masks[cells[0]] &= UInt16(1) << n }
                        if clue == n {
                            for (i, cell) in cells.enumerated() { masks[cell] &= UInt16(1) << (i + 1) }
                        }
                    }
                    if line.filter({ masks[$0].nonzeroBitCount > 1 }).count > unresolvedLimit {
                        limited[index] = [0, 0]
                    }
                }
                guard !masks.contains(0) else { return false }
                let rule = Skyscrapers.rule(n: n, rows: Array(limited.prefix(n)), cols: Array(limited.suffix(n)))
                return rule(&masks)
            }
        }

        /// A one-unknown arithmetic relation is direct. Combining up to three
        /// unresolved cells is bounded clue work, not unrestricted cage search.
        static func cageRule(n: Int, cages: [Cage], distinct: Bool, unresolvedLimit: Int) -> LatinCSP.Rule {
            { masks in
                let inspect = cages.filter { cage in
                    cage.cells.filter { masks[$0].nonzeroBitCount > 1 }.count <= unresolvedLimit
                }
                return Regions.cageRule(n: n, cages: inspect, distinct: distinct)(&masks)
            }
        }

        /// Direct: read an assigned neighbor (or the clue's own impossible
        /// extremes on initially unrestricted domains). Combined: intersect
        /// two partially constrained domains. Both only remove candidates with
        /// no supporting value, so no hidden solution is consulted.
        static func pairs(n: Int, pairs: [(Int, Int)], direct: Bool,
                          accepts: @escaping (Int, Int, Int) -> Bool) -> LatinCSP.Rule {
            { masks in
                for (index, pair) in pairs.enumerated() {
                    let (a,b) = pair
                    if direct && masks[a].nonzeroBitCount > 1 && masks[b].nonzeroBitCount > 1 {
                        // Consider the clue alone, not correlated reductions from
                        // two unresolved neighbors; those are combined reasoning.
                        let all = LatinCSP.all(n)
                        var keepA: UInt16 = 0, keepB: UInt16 = 0
                        for x in 1...n { for y in 1...n where accepts(index,x,y) {
                            keepA |= UInt16(1) << x; keepB |= UInt16(1) << y
                        }}
                        masks[a] &= keepA & all; masks[b] &= keepB & all
                    } else {
                        var keepA: UInt16 = 0, keepB: UInt16 = 0
                        for x in LatinCSP.values(masks[a], n: n) {
                            for y in LatinCSP.values(masks[b], n: n) where accepts(index,x,y) {
                                keepA |= UInt16(1) << x; keepB |= UInt16(1) << y
                            }
                        }
                        masks[a] &= keepA; masks[b] &= keepB
                    }
                    if masks[a] == 0 || masks[b] == 0 { return false }
                }
                return true
            }
        }
    }

    /// Fixed-point direct deductions, then optional hidden singles and
    /// constraint intersections. Repeat applications are not a higher tier.
    private static func propagate(_ work: inout [UInt16], model: Model, combined: Bool,
                                  budget: inout Int) -> Outcome {
        while true {
            guard budget > 0 else { return .exhausted }; budget -= 1
            let before = work
            for unit in model.units {
                var fixed: UInt16 = 0
                for i in unit where work[i].nonzeroBitCount == 1 {
                    if fixed & work[i] != 0 { return .contradiction }
                    fixed |= work[i]
                }
                for i in unit where work[i].nonzeroBitCount != 1 { work[i] &= ~fixed }
                if work.contains(0) { return .contradiction }
                if combined {
                    for value in 1...model.n {
                        let bit = UInt16(1) << value
                        let cells = unit.filter { work[$0] & bit != 0 }
                        if cells.isEmpty { return .contradiction }
                        if cells.count == 1 { work[cells[0]] = bit }
                    }
                }
            }
            guard (combined ? model.combinedRule(&work) : model.directRule(&work)), !work.contains(0) else { return .contradiction }
            if work.allSatisfy({ $0.nonzeroBitCount == 1 }) {
                return model.check(work.map { $0.trailingZeroBitCount }) ? .solved : .contradiction
            }
            if work == before { return .stalled }
        }
    }

    /// A failed candidate is eliminated only by a complete contradiction
    /// proof using a weaker solver. A viable completion or stalled branch is
    /// never accepted as an answer, never commits a guess, and never scores as
    /// higher difficulty. Repeated alternative probes consume budget only.
    private static func solve(_ work: inout [UInt16], model: Model, combined: Bool,
                              depth: Int, budget: inout Int, trace: inout Trace) -> Outcome {
        while true {
            let outcome = propagate(&work, model: model, combined: combined, budget: &budget)
            if outcome != .stalled || depth == 0 { return outcome }
            let order = work.indices.filter { work[$0].nonzeroBitCount > 1 }
                .sorted { (work[$0].nonzeroBitCount, $0) < (work[$1].nonzeroBitCount, $1) }
            var eliminated = false
            outer: for cell in order {
                for value in LatinCSP.values(work[cell], n: model.n) {
                    var branch = work, shadow = Trace()
                    let bit = UInt16(1) << value
                    branch[cell] = bit
                    let verdict = solve(&branch, model: model, combined: true, depth: depth - 1,
                                        budget: &budget, trace: &shadow)
                    if verdict == .exhausted { return .exhausted }
                    if verdict == .contradiction {
                        work[cell] &= ~bit
                        trace.alternatives += 1; trace.cells.insert(cell)
                        eliminated = true
                        break outer
                    }
                }
            }
            if !eliminated { return .stalled }
        }
    }
}
