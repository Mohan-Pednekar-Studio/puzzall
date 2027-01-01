import PuzzallKit

/// Renderer-supported TV families. All difficulty choices derive from the
/// authoritative qualified shared-engine catalogue, not legacy size labels.
/// New families enter only after their visible remote controls are present.
enum TVCatalogue {
    static let kinds: [PuzzleKind] = PuzzleKind.releasedKindsV1.filter {
        switch $0 {
        case .sudoku, .latinSquare, .magicSquare, .knightsTour, .nonogram,
             .queens, .takuzu, .lightUp, .loneNumbers, .futoshiki, .skyscrapers, .kropki,
             .jigsawSudoku, .sumCages, .cageMath: true
        default: false
        }
    }

    static func usesSharedNumberBoard(_ kind: PuzzleKind) -> Bool {
        [.futoshiki,.skyscrapers,.kropki,.jigsawSudoku,.sumCages,.cageMath].contains(kind)
    }

    static func levels(for kind: PuzzleKind) -> [Difficulty] {
        guard kinds.contains(kind) else { return [] }
        return CalibratedPuzzleGenerator.availableDifficulties(for: kind)
    }
}
