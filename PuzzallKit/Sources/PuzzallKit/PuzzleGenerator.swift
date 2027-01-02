import Foundation
import PuzzleMechanics

public enum PuzzleGenerator {
    /// Deterministically generates a puzzle. The result has already passed
    /// `PuzzleValidator`: a puzzle that fails validation is never returned.
    ///
    /// `size` overrides the difficulty's usual grid size where the type allows it
    /// (see `supportedSizes(_:)`); packs use it for 5×5 magic squares.
    /// The generator version new puzzles are built with. Puzzles that players can come back to
    /// (dailies, pack levels) must never change once shipped: see `DailyChallenge.generatorHistory`.
    public static let currentVersion = PuzzleMechanics.PuzzleGenerator.currentVersion

    public static func generate(kind: PuzzleKind, difficulty: Difficulty, seed: UInt64, size: Int? = nil,
                                version: Int = currentVersion) -> Puzzle {
        guard let shared = SharedGeneration.kind(kind) else {
            preconditionFailure("Missing neutral generator family")
        }
        return SharedGeneration.materialize(PuzzleMechanics.PuzzleGenerator.generate(
            kind: shared, difficulty: SharedGeneration.band(difficulty), seed: seed, size: size, version: version))
    }

    /// A fresh random puzzle (seed drawn from the system RNG).
    public static func random(kind: PuzzleKind, difficulty: Difficulty) -> Puzzle {
        generate(kind: kind, difficulty: difficulty, seed: UInt64.random(in: 1...UInt64.max))
    }

    /// Grid sizes a pack may ask for with a size override. Empty means the type has none.
    public static func supportedSizes(_ kind: PuzzleKind) -> Set<Int> {
        guard let shared = SharedGeneration.kind(kind) else {
            preconditionFailure("Missing neutral generator family")
        }
        return PuzzleMechanics.PuzzleGenerator.supportedSizes(shared)
    }

    /// Number grids whose Beginner puzzle is the Easy one with squares filled in. The rest
    /// get their own smaller boards or spare moves in their generators.
    static let beginnerFillsKinds: Set<PuzzleKind> = [
        .sudoku, .futoshiki, .takuzu, .latinSquare, .magicSquare, .knightsTour, .skyscrapers,
        .kropki, .jigsawSudoku, .sumCages, .cageMath,
    ]

    /// The Easy puzzle from the same seed with a third of its empty squares (at least one)
    /// filled in from the solution. More numbers never take away an answer or a deduction, so
    /// it stays unique and solvable by the same logic.
    static func beginner(from easy: Puzzle) -> Puzzle {
        var rng = SeededRandom(seed: Seeds.combine(easy.seed, Seeds.code(for: "beginner")))
        let empty = easy.givens.indices.filter { easy.givens[$0] == nil }
        var givens = easy.givens
        for i in rng.shuffled(empty).prefix((empty.count + 2) / 3) { givens[i] = easy.solution[i] }
        return Puzzle(kind: easy.kind, difficulty: .beginner, seed: easy.seed, size: easy.size,
                      givens: givens, solution: easy.solution, inequalities: easy.inequalities,
                      rowClues: easy.rowClues, columnClues: easy.columnClues, layout: easy.layout,
                      cages: easy.cages)
    }

    static func generateUnchecked(kind: PuzzleKind, difficulty: Difficulty, seed: UInt64, size: Int? = nil) -> Puzzle {
        if difficulty == .beginner && beginnerFillsKinds.contains(kind) {
            return beginner(from: generateUnchecked(kind: kind, difficulty: .easy, seed: seed, size: size))
        }
        if let size, supportedSizes(kind).contains(size) {
            switch kind {
            case .magicSquare: return MagicSquare.generate(difficulty: difficulty, seed: seed, size: size)
            default: break
            }
        }
        switch kind {
        case .sudoku: return Sudoku.generate(difficulty: difficulty, seed: seed)
        case .futoshiki: return Futoshiki.generate(difficulty: difficulty, seed: seed)
        case .takuzu: return Takuzu.generate(difficulty: difficulty, seed: seed)
        case .nonogram: return Nonogram.generate(difficulty: difficulty, seed: seed)
        case .latinSquare: return LatinSquare.generate(difficulty: difficulty, seed: seed)
        case .magicSquare: return MagicSquare.generate(difficulty: difficulty, seed: seed)
        case .maze: return Maze.generate(difficulty: difficulty, seed: seed)
        case .pegSolitaire: return PegSolitaire.generate(difficulty: difficulty, seed: seed)
        case .shapeFit: return ShapeFit.generate(difficulty: difficulty, seed: seed)
        case .sowing: return Sowing.generate(difficulty: difficulty, seed: seed)
        case .queens: return Queens.generate(difficulty: difficulty, seed: seed)
        case .mapColouring: return MapColouring.generate(difficulty: difficulty, seed: seed)
        case .knightsTour: return KnightsTour.generate(difficulty: difficulty, seed: seed)
        case .storehouseSowing: return StorehouseSowing.generate(difficulty: difficulty, seed: seed)
        case .towerOfHanoi: return TowerOfHanoi.generate(difficulty: difficulty, seed: seed)
        case .waterJugs: return WaterJugs.generate(difficulty: difficulty, seed: seed)
        case .skyscrapers: return Skyscrapers.generate(difficulty: difficulty, seed: seed)
        case .kropki: return Kropki.generate(difficulty: difficulty, seed: seed)
        case .jigsawSudoku: return JigsawSudoku.generate(difficulty: difficulty, seed: seed)
        case .sumCages: return SumCages.generate(difficulty: difficulty, seed: seed)
        case .cageMath: return CageMath.generate(difficulty: difficulty, seed: seed)
        case .lightUp: return LightUp.generate(difficulty: difficulty, seed: seed)
        case .loneNumbers: return LoneNumbers.generate(difficulty: difficulty, seed: seed)
        case .slidingTiles: return SlidingTiles.generate(difficulty: difficulty, seed: seed)
        case .mineLogic: return MineLogic.generate(difficulty: difficulty, seed: seed)
        }
    }
}

public enum PuzzleValidator {
    /// Sliding tile saves must be valid permutations reachable from the ordered goal.
    public static func isReachableSlidingTilesPosition(_ entries: [Int?]) -> Bool {
        PuzzleMechanics.PuzzleValidator.isReachableSlidingTilesPosition(entries)
    }

    public enum Issue: Equatable, Sendable {
        case malformed(String)
        case solutionBreaksRules
        case givensContradictSolution
        case noSolution
        case multipleSolutions
        case requiresGuessing
    }

    public struct Report: Sendable {
        public let issues: [Issue]
        public var isValid: Bool { issues.isEmpty }
    }

    /// Independently checks that a puzzle is well-formed, that its stored solution
    /// obeys the rules, and that the clues admit exactly that one solution.
    public static func validate(_ p: Puzzle) -> Report {
        guard let shared = SharedGeneration.neutralBoard(p) else {
            preconditionFailure("Missing neutral validator family")
        }
        return Report(issues: PuzzleMechanics.PuzzleValidator.validate(shared).issues.map { issue in
            switch issue {
            case .malformed(let text): .malformed(text)
            case .solutionBreaksRules: .solutionBreaksRules
            case .givensContradictSolution: .givensContradictSolution
            case .noSolution: .noSolution
            case .multipleSolutions: .multipleSolutions
            case .requiresGuessing: .requiresGuessing
            }
        })
    }
}

public enum Rules {
    public static func runs(_ line: [Int?]) -> [Int] {
        PuzzleMechanics.Rules.runs(line)
    }
    public static func lineIsContradictory(clue: [Int], line: [Int?]) -> Bool {
        PuzzleMechanics.Rules.lineIsContradictory(clue: clue, line: line)
    }
    public static func litCells(in p: Puzzle, entries: [Int?]) -> Set<Int> {
        guard let shared = SharedGeneration.neutralBoard(p) else { return [] }
        return PuzzleMechanics.Rules.litCells(in: shared, entries: entries)
    }
    public static func conflicts(in p: Puzzle, entries: [Int?]) -> Set<Int> {
        guard let shared = SharedGeneration.neutralBoard(p) else {
            return MineLogic.conflicts(in: p, entries: entries)
        }
        return PuzzleMechanics.Rules.conflicts(in: shared, entries: entries)
    }
    public static func groups(of p: Puzzle) -> [[Int]] {
        guard let shared = SharedGeneration.neutralBoard(p) else { return [] }
        return PuzzleMechanics.Rules.groups(of: shared)
    }
    public static func completedGroups(in p: Puzzle, entries: [Int?]) -> Set<Int> {
        guard let shared = SharedGeneration.neutralBoard(p) else { return [] }
        return PuzzleMechanics.Rules.completedGroups(in: shared, entries: entries)
    }
}
