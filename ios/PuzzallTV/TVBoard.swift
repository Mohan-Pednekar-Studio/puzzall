import PuzzallKit
import SwiftUI

/// A square grid of focusable cells. Nonograms carry their clues above and to the left.
struct TVBoard: View {
    let session: GameSession
    let press: (Int) -> Void

    private var puzzle: Puzzle { session.puzzle }
    private var size: Int { puzzle.size }

    var body: some View {
        let conflicts = session.conflicts
        let lit = puzzle.kind == .lightUp ? Rules.litCells(in:puzzle,entries:session.entries) : []
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let clue = puzzle.kind == .nonogram ? side * 0.22 : 0
            let cell = (side - clue) / CGFloat(max(1, size))
            VStack(alignment: .leading, spacing: 0) {
                if puzzle.kind == .nonogram {
                    HStack(alignment: .bottom, spacing: 0) {
                        Color.clear.frame(width: clue, height: 1)
                        ForEach(puzzle.columnClues.indices, id: \.self) { column in
                            VStack(spacing: 2) {
                                ForEach(Array(puzzle.columnClues[column].enumerated()), id: \.offset) { _, number in
                                    Text("\(number)")
                                }
                            }
                            .frame(width: cell, height: clue, alignment: .bottom)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                ForEach(0..<size, id: \.self) { row in
                    HStack(spacing: 0) {
                        if puzzle.kind == .nonogram && puzzle.rowClues.indices.contains(row) {
                            Text(puzzle.rowClues[row].map(String.init).joined(separator: " "))
                                .frame(width: clue - 12, alignment: .trailing)
                                .padding(.trailing, 12)
                        }
                        ForEach(0..<size, id: \.self) { column in
                            let index = row * size + column
                            Button { press(index) } label: {
                                face(index, side: cell, bad: conflicts.contains(index), lit: lit.contains(index))
                            }
                            .buttonStyle(TVCellStyle())
                            .accessibilityLabel(spoken(index, bad: conflicts.contains(index), lit: lit.contains(index)))
                        }
                    }
                }
            }
            .font(.system(size: max(22, cell * 0.28), weight: .semibold).monospacedDigit())
            .overlay(alignment: .bottomTrailing) { boxLines(cell: cell) }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// Sudoku's heavier lines around each box.
    @ViewBuilder
    private func boxLines(cell: CGFloat) -> some View {
        if puzzle.kind == .sudoku {
            let rows = size == 9 ? 3 : 2
            let columns = size == 4 ? 2 : 3
            Path { path in
                let side = cell * CGFloat(size)
                for line in stride(from: 0, through: size, by: columns) {
                    path.move(to: CGPoint(x: cell * CGFloat(line), y: 0))
                    path.addLine(to: CGPoint(x: cell * CGFloat(line), y: side))
                }
                for line in stride(from: 0, through: size, by: rows) {
                    path.move(to: CGPoint(x: 0, y: cell * CGFloat(line)))
                    path.addLine(to: CGPoint(x: side, y: cell * CGFloat(line)))
                }
            }
            .stroke(Color.white.opacity(0.85), lineWidth: 4)
            .frame(width: cell * CGFloat(size), height: cell * CGFloat(size))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func face(_ index: Int, side: CGFloat, bad: Bool, lit: Bool) -> some View {
        let value = session.entries[index]
        let given = session.isGiven(index)
        let dark = puzzle.kind == .queens && (index / size + index % size) % 2 == 1
        return ZStack {
            Rectangle().fill(Color.white.opacity(dark ? 0.03 : given ? 0.18 : 0.10))
            Rectangle().strokeBorder(bad ? Color.red : Color.white.opacity(0.25), lineWidth: bad ? 5 : 1)
            switch puzzle.kind {
            case .queens:
                if value == 1 {
                    Image(systemName: "crown.fill").font(.system(size: side * 0.5)).foregroundStyle(bad ? Color.red : Color.yellow)
                } else if value == 0 {
                    Image(systemName: "xmark").font(.system(size: side * 0.3)).foregroundStyle(.white.opacity(0.4))
                }
            case .takuzu:
                if let value {
                    Image(systemName:value==1 ? "sun.max.fill":"moon.fill")
                        .font(.system(size:side*0.5)).foregroundStyle(value==1 ? Color.yellow:Color.cyan)
                }
            case .lightUp:
                let wall = puzzle.layout?[index] ?? -1
                if wall != -1 {
                    Rectangle().fill(Color.black.opacity(0.85))
                    if wall>=0 { Text("\(wall)").font(.system(size:side*0.42,weight:.bold)) }
                } else {
                    if lit { Rectangle().fill(Color.yellow.opacity(0.24)) }
                    if value==1 { Image(systemName:"lightbulb.fill").font(.system(size:side*0.45)).foregroundStyle(.yellow) }
                    else if value==0 { Image(systemName:"xmark").font(.system(size:side*0.32)).foregroundStyle(.white.opacity(0.6)) }
                }
            case .mineLogic:
                MineCellArtwork(clue:puzzle.layout?[index] ?? -1,value:value,side:side,bad:bad)
            case .loneNumbers:
                if value==1 { Rectangle().fill(Color.blue.opacity(0.7)) }
                Text("\(puzzle.layout?[index] ?? 0)").font(.system(size:side*0.42,weight:.semibold))
                    .overlay {
                        if value==0 { Circle().strokeBorder(Color.green,lineWidth:3).padding(4) }
                    }
            case .nonogram:
                if value == 1 {
                    Rectangle().fill(puzzle.kind.color).padding(side * 0.1)
                } else if value == 0 {
                    Image(systemName: "xmark").font(.system(size: side * 0.35)).foregroundStyle(.white.opacity(0.4))
                }
            default:
                if let value {
                    Text("\(value)")
                        .font(.system(size: side * 0.55, weight: given ? .bold : .regular).monospacedDigit())
                        .foregroundStyle(bad ? Color.red : given ? Color.white : puzzle.kind.color)
                }
            }
        }
        .overlay { if bad { Rectangle().strokeBorder(Color.red,lineWidth:5) } }
        .frame(width: side, height: side)
    }

    private func spoken(_ index: Int, bad: Bool, lit: Bool) -> String {
        let value = session.entries[index]
        let content: String
        switch puzzle.kind {
        case .queens: content = value == 1 ? "queen" : value == 0 ? "crossed out" : "empty"
        case .nonogram:
            let r=index/size,c=index%size
            let mark=value==1 ? "filled":value==0 ? "crossed out":"empty"
            let row=puzzle.rowClues[r].map(String.init).joined(separator:" "),col=puzzle.columnClues[c].map(String.init).joined(separator:" ")
            content="\(mark), row clues \(row.isEmpty ? "none":row), column clues \(col.isEmpty ? "none":col)"
        case .takuzu: content=value==1 ? "sun":value==0 ? "moon":"empty"
        case .lightUp:
            let wall=puzzle.layout?[index] ?? -1
            if wall != -1 { content=wall<0 ? "wall":"wall clue \(wall)" }
            else { content=(value==1 ? "lamp":value==0 ? "crossed out":"empty")+(lit ? ", lit":", unlit") }
        case .mineLogic: content=MineCellArtwork.spoken(clue:puzzle.layout?[index] ?? -1,value:value)
        case .loneNumbers: content="printed number \(puzzle.layout?[index] ?? 0), "+(value==1 ? "shaded":value==0 ? "kept":"unmarked")
        default: content = value.map { "\($0)" } ?? "empty"
        }
        return "Row \(index / size + 1), column \(index % size + 1), \(content)"
            + (session.isGiven(index) ? ", given" : "") + (bad ? ", breaks a rule" : "")
    }
}

/// A focused square gets a bright frame and lifts a little, without pushing its neighbours.
struct TVCellStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Cell(configuration: configuration)
    }

    private struct Cell: View {
        let configuration: Configuration
        @Environment(\.isFocused) private var focused

        var body: some View {
            configuration.label
                .overlay { Rectangle().strokeBorder(Color.white, lineWidth: focused ? 7 : 0) }
                .scaleEffect(configuration.isPressed ? 0.96 : focused ? 1.08 : 1)
                .shadow(color: .black.opacity(focused ? 0.6 : 0), radius: 14)
                .animation(.easeOut(duration: 0.12), value: focused)
        }
    }
}
