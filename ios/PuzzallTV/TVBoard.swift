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
                                face(index, side: cell, bad: conflicts.contains(index))
                            }
                            .buttonStyle(TVCellStyle())
                            .accessibilityLabel(spoken(index, bad: conflicts.contains(index)))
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

    private func face(_ index: Int, side: CGFloat, bad: Bool) -> some View {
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
        .frame(width: side, height: side)
    }

    private func spoken(_ index: Int, bad: Bool) -> String {
        let value = session.entries[index]
        let content: String
        switch puzzle.kind {
        case .queens: content = value == 1 ? "queen" : value == 0 ? "crossed out" : "empty"
        case .nonogram: content = value == 1 ? "filled" : value == 0 ? "crossed out" : "empty"
        default: content = value.map { "\($0)" } ?? "empty"
        }
        return "Row \(index / size + 1), column \(index % size + 1), \(content)"
            + (session.isGiven(index) ? ", given" : "") + (bad ? ", breaks a rule" : "")
    }
}

/// A focused square gets a bright frame and lifts a little, without pushing its neighbours.
private struct TVCellStyle: ButtonStyle {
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
