/// Solo play offers all five levels for every family. Where a level is proof-certified
/// (`CalibratedPuzzleGenerator`) the board is the certified one; elsewhere it is the historic
/// board for that level name (bigger, sparser or tighter, not harder reasoning). Those extra
/// boards carry no `calibratedRecipe` and are never a source for League selection.
public enum SoloLevels {
    public static func generate(kind: PuzzleKind, difficulty: Difficulty, seed: UInt64) -> Puzzle? {
        if CalibratedPuzzleGenerator.supports(difficulty, for: kind) {
            // A certified miss stays a miss: never swap in an uncertified board.
            return CalibratedPuzzleGenerator.generate(kind: kind, difficulty: difficulty, seed: seed)
        }
        return PuzzleGenerator.generate(kind: kind, difficulty: difficulty, seed: seed, version: 1)
    }

    /// The level to clear before `difficulty` opens, if any. Levels open in order; a certified
    /// level also opens by clearing the certified level below it, so the extra ones in between
    /// never take away access a player already had.
    public static func prerequisite(kind: PuzzleKind, difficulty: Difficulty,
                                    mastered: Set<Difficulty>) -> Difficulty? {
        let all = Difficulty.allCases
        guard let index = all.firstIndex(of: difficulty), index > 0,
              !mastered.contains(difficulty), !mastered.contains(all[index - 1]) else { return nil }
        switch CalibratedModePolicy.atlasAvailability(kind: kind, tier: difficulty, mastered: mastered) {
        case .available: return nil
        case .locked(let previous): return previous
        case .unsupported: return all[index - 1]
        }
    }
}
