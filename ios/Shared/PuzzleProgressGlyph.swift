import PuzzallKit
import SwiftUI

// Same established family palette and glyphs used by the app, widgets and Watch.
extension PuzzleKind {
    /// Each puzzle type is a planet with its own palette.
    var color: Color {
        switch self {
        case .sudoku: Color(red: 0.36, green: 0.62, blue: 1.0)
        case .futoshiki: Color(red: 0.70, green: 0.48, blue: 1.0)
        case .takuzu: Color(red: 1.0, green: 0.70, blue: 0.30)
        case .nonogram: Color(red: 1.0, green: 0.42, blue: 0.68)
        case .latinSquare: Color(red: 0.26, green: 0.84, blue: 0.72)
        case .magicSquare: Color(red: 0.98, green: 0.84, blue: 0.36)
        case .maze: Color(red: 0.55, green: 0.88, blue: 0.36)
        case .pegSolitaire: Color(red: 1.0, green: 0.50, blue: 0.45)
        case .shapeFit: Color(red: 0.42, green: 0.84, blue: 0.98)
        case .sowing: Color(red: 0.86, green: 0.66, blue: 0.40)
        case .queens: Color(red: 0.92, green: 0.56, blue: 0.98)
        case .mapColouring: Color(red: 0.40, green: 0.80, blue: 0.62)
        case .knightsTour: Color(red: 0.62, green: 0.70, blue: 1.0)
        case .storehouseSowing: Color(red: 0.62, green: 0.82, blue: 0.40)
        case .towerOfHanoi: Color(red: 1.0, green: 0.58, blue: 0.30)
        case .waterJugs: Color(red: 0.30, green: 0.76, blue: 1.0)
        case .skyscrapers: Color(red: 0.56, green: 0.64, blue: 0.98)
        case .kropki: Color(red: 0.92, green: 0.92, blue: 0.96)
        case .jigsawSudoku: Color(red: 0.98, green: 0.52, blue: 0.62)
        case .sumCages: Color(red: 0.98, green: 0.84, blue: 0.36)
        case .cageMath: Color(red: 0.46, green: 0.90, blue: 0.56)
        case .lightUp: Color(red: 1.0, green: 0.86, blue: 0.36)
        case .loneNumbers: Color(red: 0.50, green: 0.80, blue: 0.98)
        case .slidingTiles: Color(red: 0.40, green: 0.85, blue: 0.82)
        case .mineLogic: Color(red: 1.0, green: 0.56, blue: 0.48)
        }
    }

    var symbol: String {
        switch self {
        case .sudoku: "square.grid.3x3.fill"
        case .futoshiki: "lessthan"
        case .takuzu: "circle.lefthalf.filled"
        case .nonogram: "paintbrush.pointed.fill"
        case .latinSquare: "tablecells.fill"
        case .magicSquare: "sum"
        case .maze: "arrow.triangle.turn.up.right.diamond.fill"
        case .pegSolitaire: "circle.grid.cross.fill"
        case .shapeFit: "puzzlepiece.fill"
        case .sowing: "leaf.fill"
        case .queens: "crown.fill"
        case .mapColouring: "map.fill"
        case .knightsTour: "point.topleft.down.to.point.bottomright.curvepath.fill"
        case .storehouseSowing: "tray.2.fill"
        case .towerOfHanoi: "square.stack.3d.up.fill"
        case .waterJugs: "drop.fill"
        case .skyscrapers: "building.2.fill"
        case .kropki: "circle.circle.fill"
        case .jigsawSudoku: "puzzlepiece.fill"
        case .sumCages: "plus.square.dashed"
        case .cageMath: "plusminus.circle.fill"
        case .lightUp: "lightbulb.fill"
        case .loneNumbers: "circle.grid.3x3.fill"
        case .slidingTiles: "square.grid.3x3.fill"
        case .mineLogic: "circle.hexagongrid.fill"
        }
    }

}

// Marks are visible shapes, not just color. The family icon itself remains
// recognizable even when completed; the next playable slot has an outline.
struct PuzzleProgressGlyph: View {
    let family: PuzzleKind
    var mark: PuzzleProgressMark? = nil
    var next = false
    let size: CGFloat
    /// Tinted and vibrant widgets discard colour and keep only opacity, so the
    /// badge mark must be cut out of its disc rather than painted over it.
    var tinted = false

    private var badge: String? {
        switch mark {
        case .solved: "checkmark"
        case .skipped: "minus"
        case .waiting: "clock"
        case .unavailable: "lock.fill"
        case .resume: "play.fill"
        case .ready, nil: nil
        }
    }

    private var subdued: Bool { mark == .waiting || mark == .unavailable || mark == .skipped }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: size * 0.22)
                .fill(family.color.opacity(subdued ? 0.08 : 0.18))
            Image(systemName: family.symbol)
                .font(.system(size: size * 0.52, weight: .semibold))
                .foregroundStyle(family.color.opacity(subdued ? 0.65 : 1))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if next {
                RoundedRectangle(cornerRadius: size * 0.22)
                    .strokeBorder(.primary, lineWidth: max(1, size * 0.065))
            }
            if let badge, tinted {
                Image(systemName: badge + ".circle.fill")
                    .resizable()
                    .frame(width: size * 0.44, height: size * 0.44)
                    .offset(x: size * 0.06, y: size * 0.06)
            } else if let badge {
                Image(systemName: badge)
                    .font(.system(size: max(7, size * 0.25), weight: .bold))
                    .foregroundStyle(mark == .solved ? .black : .white)
                    .frame(width: size * 0.44, height: size * 0.44)
                    .background(mark == .solved ? Color.mint : Color(red: 0.14, green: 0.12, blue: 0.25), in: Circle())
                    .offset(x: size * 0.06, y: size * 0.06)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(family.displayName + (mark.map { ", " + $0.label } ?? "") + (next ? ", Next puzzle" : ""))
    }
}
