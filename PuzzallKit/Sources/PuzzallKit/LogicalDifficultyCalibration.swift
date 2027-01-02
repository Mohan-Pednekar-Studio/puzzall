import Foundation
import PuzzleMechanics

/// Versioned, *shadow-only* reasoning evidence. The requested generation tier,
/// duration, board size, solve length and reference score never select a band.
/// This is an engineering calibration model, not an empirical human rating.
public enum LogicalDifficultyCalibration {
    public static let version = PuzzleMechanics.LogicalDifficultyCalibration.version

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
        /// Direct/combined deduction strategies have depth zero; contradiction
        /// nesting 1…3. Family-specific planning proofs report nil here.
        public let contradictionDepth: Int?
        /// Top-level alternative eliminations, not speculative search nodes.
        public let provedAlternatives: Int
        public let decisiveCells: Int
        /// Work is reported independently. It has no weight in the band.
        public let emptyCells: Int
        public let proofOperations: Int
    }

    static let maxOperations = PuzzleMechanics.LogicalDifficultyCalibration.ordinaryOperationLimit

    public static func assess(_ puzzle: Puzzle) -> Evidence {
        assess(puzzle, operationLimit: maxOperations)
    }

    static func assess(_ puzzle: Puzzle, operationLimit: Int) -> Evidence {
        guard let neutral = SharedGeneration.neutralBoard(puzzle) else {
            preconditionFailure("Missing neutral proof family")
        }
        let proof = PuzzleMechanics.LogicalDifficultyCalibration.boundedAssess(neutral, operationLimit: operationLimit)
        guard let status = Status(rawValue: proof.status.rawValue) else {
            preconditionFailure("Unknown neutral proof status")
        }
        return .init(version: proof.version, family: puzzle.kind, status: status,
                     provisionalBand: localBand(proof.provisionalBand),
                     contradictionDepth: proof.contradictionDepth,
                     provedAlternatives: proof.provedAlternatives,
                     decisiveCells: proof.decisiveCells, emptyCells: proof.emptyCells,
                     proofOperations: proof.proofOperations)
    }

    /// Exclusive shadow proof. Singular is deliberately not a Difficulty
    /// case. Every ordinary strategy must conclusively stall; an exhausted
    /// ordinary proof cannot be reinterpreted as harder reasoning.
    enum SingularStatus: String, Codable, Hashable, Sendable {
        case certified, ordinaryAdequate, outsideProofBudget, unsupportedFamily, invalidBoard, insufficientEndurance
    }
    struct SingularEvidence: Codable, Sendable {
        let status: SingularStatus
        let family: PuzzleKind
        let ordinaryBand: Difficulty?
        let depth: Int?
        let provedAlternatives: Int
        let decisiveCells: Int
        let emptyCells: Int
        let operations: Int
    }
    static func assessSingular(_ puzzle: Puzzle, operationLimit: Int = PuzzleMechanics.LogicalDifficultyCalibration.extendedOperationLimit) -> SingularEvidence {
        guard let neutral = SharedGeneration.neutralBoard(puzzle) else {
            preconditionFailure("Missing neutral proof family")
        }
        let proof = PuzzleMechanics.LogicalDifficultyCalibration.boundedAssessSingular(neutral, operationLimit: operationLimit)
        guard let status = SingularStatus(rawValue: proof.status.rawValue) else {
            preconditionFailure("Unknown neutral extended proof status")
        }
        return .init(status: status, family: puzzle.kind, ordinaryBand: localBand(proof.ordinaryBand),
                     depth: proof.depth, provedAlternatives: proof.provedAlternatives,
                     decisiveCells: proof.decisiveCells, emptyCells: proof.emptyCells,
                     operations: proof.operations)
    }

    public static let instrumentedFamilies = Set(PuzzleKind.allCases.filter { kind in
        guard let shared = SharedGeneration.kind(kind) else { return false }
        return PuzzleMechanics.LogicalDifficultyCalibration.instrumentedFamilies.contains(shared)
    })

    private static func localBand(_ band: PuzzleMechanics.Difficulty?) -> Difficulty? {
        guard let band else { return nil }
        guard let result = Difficulty(rawValue: band.rawValue) else {
            preconditionFailure("Unknown neutral proof difficulty")
        }
        return result
    }
}
