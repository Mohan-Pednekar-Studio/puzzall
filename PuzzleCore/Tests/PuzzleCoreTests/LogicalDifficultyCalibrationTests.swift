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
            let board = PuzzleGenerator.generate(kind: kind, difficulty: .easy, seed: 1405)
            var givens = board.solution.map(Optional.some); givens[0] = nil
            let direct = relabel(board, .expert, givens: givens)
            let evidence = LogicalDifficultyCalibration.assess(direct)
            XCTAssertEqual(evidence.status, .measured, "\(kind)")
            XCTAssertEqual(evidence.provisionalBand, .beginner, "\(kind)")
            XCTAssertEqual(evidence.provedAlternatives, 0)
            XCTAssertEqual(evidence.emptyCells, 1)
            XCTAssertEqual(evidence, LogicalDifficultyCalibration.assess(relabel(direct, .beginner)))
        }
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

    func testUninstrumentedFamilyIsNotAClaimOfSingleTierOrLowDifficulty() {
        // Hanoi's existing longest tier may only add recursive working moves;
        // never certify it using the nominal Cosmic label.
        let puzzle = PuzzleGenerator.generate(kind: .towerOfHanoi, difficulty: .expert, seed: 690)
        let evidence = LogicalDifficultyCalibration.assess(puzzle)
        XCTAssertEqual(evidence.status, .notInstrumented)
        XCTAssertNil(evidence.provisionalBand)
        XCTAssertEqual(evidence.proofOperations, 0)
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
