import PuzzallKit

/// Renderer-supported TV families. All difficulty choices derive from the
/// authoritative qualified shared-engine catalogue, not legacy size labels.
/// New families enter only after their visible remote controls are present.
enum TVCatalogue {
    static let kinds: [PuzzleKind] = PuzzleKind.releasedKindsV1.filter {
        switch $0 {
        case .sudoku, .latinSquare, .magicSquare, .knightsTour, .nonogram,
             .queens, .takuzu, .lightUp, .loneNumbers, .futoshiki, .skyscrapers, .kropki,
             .jigsawSudoku, .sumCages, .cageMath, .pegSolitaire, .sowing, .storehouseSowing,
             .towerOfHanoi, .waterJugs, .mapColouring, .shapeFit, .maze: true
        default: false
        }
    }

    static func usesSharedNumberBoard(_ kind: PuzzleKind) -> Bool {
        [.futoshiki,.skyscrapers,.kropki,.jigsawSudoku,.sumCages,.cageMath].contains(kind)
    }

    static func validSpecialSession(_ session:GameSession) -> Bool {
        guard session.puzzle.kind.isMoveBased || [.mapColouring,.shapeFit,.maze].contains(session.puzzle.kind) else { return true }
        guard let type = TinyPuzzle.allCases.first(where: { $0.kind == session.puzzle.kind }) else { return false }
        return WatchQualifiedPractice.valid(session,type:type)
    }

    static func levels(for kind: PuzzleKind) -> [Difficulty] {
        guard kinds.contains(kind) else { return [] }
        return CalibratedPuzzleGenerator.availableDifficulties(for: kind)
    }
}
