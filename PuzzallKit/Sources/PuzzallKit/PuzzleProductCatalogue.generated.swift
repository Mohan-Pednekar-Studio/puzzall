// Generated from config/puzzle-catalogue.json by tools/generate-puzzle-catalogue.mjs.
// Do not hand-edit. Product selection only; bands come from the engine.
public extension PuzzleKind {
    static let releasedKindsV1: [PuzzleKind] = [.sudoku, .futoshiki, .takuzu, .nonogram, .latinSquare, .magicSquare, .maze, .pegSolitaire, .shapeFit, .sowing, .queens, .mapColouring, .knightsTour, .storehouseSowing, .towerOfHanoi, .waterJugs, .skyscrapers, .kropki, .jigsawSudoku, .sumCages, .cageMath, .lightUp, .loneNumbers]
    static let internalSoloKindsV1: [PuzzleKind] = releasedKindsV1 + [.slidingTiles, .mineLogic]
}
