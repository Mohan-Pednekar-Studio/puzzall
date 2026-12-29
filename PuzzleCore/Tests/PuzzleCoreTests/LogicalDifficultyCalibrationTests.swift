import XCTest
@testable import PuzzleCore

final class LogicalDifficultyCalibrationTests: XCTestCase {
    private func relabel(_ p: Puzzle, _ d: Difficulty, givens: [Int?]? = nil,
                         solution: [Int]? = nil) -> Puzzle {
        Puzzle(kind: p.kind, difficulty: d, seed: p.seed, size: p.size,
               givens: givens ?? p.givens, solution: solution ?? p.solution,
               inequalities: p.inequalities, rowClues: p.rowClues, columnClues: p.columnClues,
               layout: p.layout, cages: p.cages)
    }

    func testDirectOneCellProofIsLunarRegardlessOfLabelOrGridSize() {
        // Derive a one-cell educational test position from a generated board;
        // no player-facing fixed puzzle or solution is introduced.
        for kind in PuzzleKind.allCases where LogicalDifficultyCalibration.instrumentedFamilies.contains(kind) {
            if [.maze, .shapeFit].contains(kind) || kind.isMoveBased { continue }
            let board = PuzzleGenerator.generate(kind: kind, difficulty: .easy, seed: 1405)
            var givens = board.solution.map(Optional.some)
            // Queens and map boards have different variable granularity. Keep
            // legal givens (whole regions and queens only), not invisible marks.
            switch kind {
            case .queens:
                givens = board.solution.map { $0 == 1 ? 1 : nil }
                if let queen = board.solution.firstIndex(of: 1) { givens[queen] = nil }
            case .mapColouring:
                let region = board.layout![0]
                for i in board.givens.indices where board.layout![i] == region { givens[i] = nil }
            case .lightUp:
                let white = board.solution.indices.first { board.layout![$0] == LightUp.white && board.solution[$0] == 0 }!
                givens[white] = nil  // an existing bulb forces it to remain dark
            case .loneNumbers:
                let shaded = board.solution.firstIndex(of: 1)!
                let neighbor = MapColouring.neighbours(shaded, n: board.size).first!
                givens[neighbor] = nil  // adjacent to a known shaded square
            default: givens[0] = nil
            }
            let direct = relabel(board, .expert, givens: givens)
            let evidence = LogicalDifficultyCalibration.assess(direct)
            XCTAssertEqual(evidence.status, .measured, "\(kind)")
            XCTAssertEqual(evidence.provisionalBand, .beginner, "\(kind)")
            XCTAssertEqual(evidence.provedAlternatives, 0)
            XCTAssertEqual(evidence.emptyCells, givens.filter { $0 == nil }.count)
            XCTAssertEqual(evidence, LogicalDifficultyCalibration.assess(relabel(direct, .beginner)))
        }
    }

    func testRepeatingDirectDeductionsDoesNotRaiseReasoningBand() {
        let board = PuzzleGenerator.generate(kind: .latinSquare, difficulty: .hard, seed: 711)
        var small = board.solution.map(Optional.some); small[0] = nil
        var long = board.solution.map(Optional.some)
        for row in 0..<board.size { long[row * board.size + row] = nil }
        let a = LogicalDifficultyCalibration.assess(relabel(board, .beginner, givens: small))
        let b = LogicalDifficultyCalibration.assess(relabel(board, .expert, givens: long))
        XCTAssertEqual(a.provisionalBand, .beginner)
        XCTAssertEqual(b.provisionalBand, a.provisionalBand)
        XCTAssertGreaterThan(b.emptyCells, a.emptyCells)
    }

    func testNominalDifficultyCannotInfluenceProofAndBudgetFailsClosed() {
        let board = PuzzleGenerator.generate(kind: .sudoku, difficulty: .medium, seed: 613)
        let evidence = LogicalDifficultyCalibration.assess(board)
        XCTAssertEqual(evidence, LogicalDifficultyCalibration.assess(relabel(board, .beginner)))
        XCTAssertEqual(evidence, LogicalDifficultyCalibration.assess(relabel(board, .expert)))
        let exhausted = LogicalDifficultyCalibration.assess(board, operationLimit: 0)
        XCTAssertEqual(exhausted.status, .outsideProofBudget)
        XCTAssertNil(exhausted.provisionalBand)
        XCTAssertEqual(exhausted.proofOperations, 0)
    }

    func testCorruptedReferenceAndMultipleSolutionsNeverGetCertified() {
        let p = PuzzleGenerator.generate(kind: .latinSquare, difficulty: .easy, seed: 211)
        var invalid = p.solution; invalid[0] = 0
        XCTAssertEqual(LogicalDifficultyCalibration.assess(relabel(p, .expert, solution: invalid)).status, .invalidBoard)
        let empty = relabel(p, .expert, givens: Array(repeating: nil, count: p.cellCount))
        let result = LogicalDifficultyCalibration.assess(empty, operationLimit: 500)
        XCTAssertNil(result.provisionalBand)
        XCTAssertEqual(result.status, .outsideProofBudget)
    }

    func testSpatialLabelsAreNotEvidenceAndBudgetFailsClosed() {
        for kind in [PuzzleKind.maze, .shapeFit] {
            let board = PuzzleGenerator.generate(kind: kind, difficulty: .easy, seed: 640)
            let evidence = LogicalDifficultyCalibration.assess(board)
            XCTAssertEqual(evidence, LogicalDifficultyCalibration.assess(relabel(board, .expert)))
            XCTAssertEqual(evidence, LogicalDifficultyCalibration.assess(relabel(board, .beginner)))
            XCTAssertNotEqual(evidence.status, .invalidBoard)
            XCTAssertEqual(LogicalDifficultyCalibration.assess(board, operationLimit: 0).status, .outsideProofBudget)
            XCTAssertNil(LogicalDifficultyCalibration.assess(board, operationLimit: 0).provisionalBand)
        }
    }

    func testMoveProofsUseActualMovesAndDoNotUseNominalTier() {
        for kind in PuzzleKind.allCases where kind.isMoveBased {
            let puzzle = PuzzleGenerator.generate(kind: kind, difficulty: .easy, seed: 690)
            let evidence = LogicalDifficultyCalibration.assess(puzzle)
            XCTAssertEqual(evidence, LogicalDifficultyCalibration.assess(relabel(puzzle, .expert)), "\(kind)")
            XCTAssertEqual(evidence, LogicalDifficultyCalibration.assess(relabel(puzzle, .beginner)), "\(kind)")
            XCTAssertNotEqual(evidence.status, .invalidBoard, "\(kind)")
            XCTAssertNil(LogicalDifficultyCalibration.assess(puzzle, operationLimit: 0).provisionalBand)
        }
    }

    func testLongHanoiDoesNotRaiseTheRecursiveStrategyBand() {
        for tier in Difficulty.allCases {
            let puzzle = PuzzleGenerator.generate(kind: .towerOfHanoi, difficulty: tier, seed: 690)
            let evidence = LogicalDifficultyCalibration.assess(puzzle)
            XCTAssertEqual(evidence.status, .measured)
            XCTAssertEqual(evidence.provisionalBand, .easy)
        }
    }

    func testStratifiedGeneratedShadowCorpus() {
        // Return reproducible trace/band rows in hosted CI. These are engineering
        // hypotheses, not a shipped family support matrix or human timing claim.
        for kind in PuzzleKind.allCases where LogicalDifficultyCalibration.instrumentedFamilies.contains(kind) {
            for requested in Difficulty.allCases {
                let seed = Seeds.combine(0x43414C4942524154, Seeds.code(for: kind), Seeds.code(for: requested))
                let board = PuzzleGenerator.generate(kind: kind, difficulty: requested, seed: seed)
                let evidence = LogicalDifficultyCalibration.assess(board, operationLimit: 5_000)
                XCTAssertNotEqual(evidence.status, .invalidBoard, "\(kind) \(requested)")
                XCTAssertEqual(evidence.provisionalBand != nil, evidence.status == .measured)
                XCTAssertLessThanOrEqual(evidence.proofOperations, 5_000)
                print("CALIBRATION_V1 \(kind.rawValue) \(requested.rawValue) \(seed) \(evidence.status.rawValue) \(evidence.provisionalBand?.rawValue ?? "none") depth=\(evidence.contradictionDepth ?? -1) decisive=\(evidence.decisiveCells) effort=\(evidence.emptyCells) operations=\(evidence.proofOperations)")
            }
        }
    }
}
