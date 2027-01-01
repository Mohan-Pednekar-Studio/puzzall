import Foundation
import PuzzleMechanics

// Host-only exact seeded witnesses from the shared engine. The answers are
// emitted only into temporary host-test output, never staged into an APK.
let root: UInt64 = 20270102
for kind: PuzzleKind in [.nonogram,.queens,.lightUp,.loneNumbers] {
    for band in CalibratedPuzzleGenerator.availableDifficulties(for:kind) {
        guard let board = CalibratedPuzzleGenerator.generate(kind:kind,difficulty:band,seed:root)
        else { fatalError("Required actual seed witness unavailable") }
        print([kind.rawValue,band.rawValue,String(root),String(board.seed),String(board.size),
               board.solution.map(String.init).joined(separator:",")].joined(separator:"\t"))
    }
}
