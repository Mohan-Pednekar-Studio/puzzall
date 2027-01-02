import PuzzallKit
import SwiftUI

/// Reused Mine Logic glyphs on each Apple form factor; underlying clue and
/// mark state comes from the one shared neutral board.
struct MineCellArtwork: View {
    static let mineColor=Color(red:1.0,green:0.56,blue:0.48)
    let clue:Int
    let value:Int?
    let side:CGFloat
    let bad:Bool
    var body:some View {
        if clue>=0 {
            Text(String(clue)).font(.system(size:side*0.5,weight:.bold,design:.rounded))
                .foregroundStyle(bad ? Color.red:Color.white)
        } else if value==1 {
            Image(systemName:"circle.hexagongrid.fill").font(.system(size:side*0.45))
                .foregroundStyle(Self.mineColor)
        } else if value==0 {
            Image(systemName:"xmark").font(.system(size:side*0.28,weight:.medium))
                .foregroundStyle(.white.opacity(0.45))
        }
    }
    static func spoken(clue:Int,value:Int?)->String {
        if clue>=0 {return "Clue \(clue)"}
        return value==1 ? "Mine":value==0 ? "Cross":"Empty"
    }
}

#if !os(watchOS) && !os(tvOS)
/// Mine logic: numbered cells and open cells. Tap an open cell for a mine, again for a cross,
/// again to clear.
struct MineLogicBoard: View {
    static let mineColor = MineCellArtwork.mineColor

    let session: GameSession
    let conflicts: Set<Int>
    var hintCells: Set<Int> = []
    let onTap: (Int) -> Void

    private var n: Int { session.puzzle.size }
    private var layout: [Int] { session.puzzle.layout ?? [] }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / CGFloat(n)
            ZStack(alignment: .topLeading) {
                ForEach(0..<(n * n), id: \.self) { i in
                    square(i, size: cell)
                        .frame(width: cell, height: cell)
                        .hintGlow(hintCells.contains(i), cornerRadius: 2)
                        .boardHover(cornerRadius: 2)
                        .offset(x: CGFloat(i % n) * cell, y: CGFloat(i / n) * cell)
                }
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Theme.gridLineBold, lineWidth: 1.5)
                    .frame(width: side, height: side)
                    .allowsHitTesting(false)
            }
            .frame(width: side, height: side, alignment: .topLeading)
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture().onEnded { value in
                    let col = min(n - 1, max(0, Int(value.location.x / cell)))
                    let row = min(n - 1, max(0, Int(value.location.y / cell)))
                    onTap(row * n + col)
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    @ViewBuilder
    private func square(_ i: Int, size: CGFloat) -> some View {
        let code = layout.indices.contains(i) ? layout[i] : -1
        let value = session.entries[i]
        let bad = conflicts.contains(i)
        ZStack {
            Rectangle().fill(code < 0 ? Color.white.opacity(0.14) : Color.black.opacity(0.55))
            Rectangle().strokeBorder(Theme.gridLine, lineWidth: 0.5)
            if bad { Rectangle().strokeBorder(Theme.conflict, lineWidth: 2) }
            MineCellArtwork(clue:code,value:value,side:size,bad:bad)

        }
        .animation(.spring(response: 0.25, dampingFraction: 0.65), value: value)
        .accessibilityElement()
        .accessibilityLabel(label(i, code: code, value: value, bad: bad))
        .accessibilityIdentifier("minelogic-cell-\(i)")
        .accessibilityAction { onTap(i) }
    }

    private func label(_ i: Int, code: Int, value: Int?, bad: Bool) -> String {
        let place = "Row \(i / n + 1), column \(i % n + 1)"
        if code >= 0 { return "\(place), number \(code)\(bad ? ", wrong number of mines" : "")" }
        return "\(place), \(value == 1 ? "mine" : value == 0 ? "crossed out" : "empty")"
    }
}

#endif
