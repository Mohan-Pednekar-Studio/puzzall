import PuzzallKit
import SwiftUI

/// A miniature tangram-like board with actual whole-piece placement. The compact
/// right rail leaves the central board as large as possible on a Watch screen.
struct TinyShapeBoard: View {
    let session: GameSession
    let size: CGSize
    let place: (Int, [GridPoint], Int) -> Void
    let remove: (Int) -> Void
    let select: () -> Void

    @State private var piece = 1
    @State private var orientation: [GridPoint] = []
    #if os(tvOS)
    @FocusState private var focus: String?
    #endif

    private var puzzle: Puzzle { session.puzzle }
    private var pieces: [[GridPoint]] { puzzle.shapePieces }
    private var shape: [GridPoint] {
        orientation.isEmpty ? TinyShapeFit.baseShape(piece: piece, puzzle: puzzle) : orientation
    }
    private var railWidth: CGFloat {
        #if os(tvOS)
        210
        #else
        puzzle.calibratedRecipe != nil ? 100 : min(44, max(36, size.width * 0.28))
        #endif
    }
    private var side: CGFloat { max(1, min(size.height, size.width - railWidth - 4)) }
    private var unit: CGFloat { side / CGFloat(max(1, puzzle.size)) }
    private let palette: [Color] = [.cyan, .pink, .green, .yellow]
    private func color(_ id: Int) -> Color { palette[(max(id, 1) - 1) % palette.count] }

    var body: some View {
        HStack(spacing: 4) {
            board
            rail
                .frame(width: railWidth, height: size.height)
        }
        .frame(width: size.width, height: size.height)
        .onChange(of: puzzle.id) { _, _ in piece = 1; orientation = [] }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Shape fit")
    }

    private var board: some View {
        let anchors = TinyShapeFit.legalAnchors(piece: piece, shape: shape, session: session)
        return ZStack(alignment: .topLeading) {
            Color.clear.frame(width: side, height: side)
            ForEach(0..<puzzle.cellCount, id: \.self) { i in
                let value = session.entries[i]
                let outside = session.isGiven(i)
                let legal = anchors.contains(i)
                Button {
                    guard legal else { return }
                    place(piece, shape, i)
                } label: {
                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: max(1, unit * 0.10))
                            .fill(outside ? Color.clear : value.map { color($0).opacity(0.75) } ?? Color.gray.opacity(0.25))
                        if !outside {
                            RoundedRectangle(cornerRadius: max(1, unit * 0.10))
                                .strokeBorder(Color.white.opacity(0.42), lineWidth: 0.7)
                        }
                        if let value, value > 0 {
                            Text("\(value)").font(.system(size: max(7, unit * 0.35), weight: .bold))
                                .foregroundStyle(value == 4 ? Color.black : Color.white)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        if legal {
                            Circle().fill(Color.white).frame(width: max(2, unit * 0.14), height: max(2, unit * 0.14))
                                .padding(2)
                        }
                        #if os(tvOS)
                        if focus=="cell-\(i)" {RoundedRectangle(cornerRadius:5).strokeBorder(.white,lineWidth:4)}
                        #endif
                    }
                    .frame(width: max(1, unit - 1), height: max(1, unit - 1))
                    .frame(width: unit, height: unit)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                #if os(tvOS)
                .focused($focus,equals:"cell-\(i)")
                #endif
                .disabled(!legal || session.completed)
                .position(x: (CGFloat(i % puzzle.size) + 0.5) * unit, y: (CGFloat(i / puzzle.size) + 0.5) * unit)
                .accessibilityLabel("Row \(i / puzzle.size + 1), column \(i % puzzle.size + 1)")
                .accessibilityValue(outside ? "Outside" + (legal ? ", legal anchor" : "") :
                                    (value.map { "Piece \($0)" } ?? "Empty") + (legal ? ", legal anchor" : ""))
                .accessibilityIdentifier("tiny-shape-cell-\(i)")
            }
        }
        .frame(width: side, height: side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Shape outline")
    }

    private var rail: some View {
        #if os(tvOS)
        let height:CGFloat=94
        #else
        let height = puzzle.calibratedRecipe != nil ? 44 : max(16, min(26, (size.height - 44) / 2))
        #endif
        let columns = [GridItem(.flexible(), spacing: 2), GridItem(.flexible(), spacing: 2)]
        return VStack(spacing: 3) {
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(pieces.indices, id: \.self) { i in
                    let id = i + 1
                    let selected = piece == id
                    let placed = session.completedGroups.contains(i)
                    Button {
                        piece = id; orientation = TinyShapeFit.baseShape(piece: id, puzzle: puzzle)
                        select()
                    } label: {
                        shapeIcon(selected ? shape : TinyShapeFit.baseShape(piece: id, puzzle: puzzle), color: color(id))
                            .padding(2)
                            .frame(height: height)
                            .background(selected ? color(id).opacity(0.19) : Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(selected ? color(id) : Color.clear, lineWidth: 1))
                            .overlay(alignment: .bottomTrailing) {
                                if placed { Image(systemName: "checkmark.circle.fill").font(.system(size: 7)).foregroundStyle(.mint) }
                            }
                    }
                    .buttonStyle(.plain)
                    #if os(tvOS)
                    .focused($focus,equals:"piece-\(id)")
                    .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(focus=="piece-\(id)" ? Color.white:Color.clear,lineWidth:3))
                    #endif
                    .disabled(session.completed)
                    .accessibilityLabel("Piece \(id)")
                    .accessibilityValue(placed ? "Placed" : "Not placed")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("tiny-shape-piece-\(id)")
                }
            }
            HStack(spacing: 2) {
                icon("rotate.right", label: "Rotate piece", id: "tiny-shape-rotate") {
                    orientation = TinyShapeFit.rotate(shape); select()
                }
                icon("arrow.left.and.right", label: "Flip piece", id: "tiny-shape-flip") {
                    orientation = TinyShapeFit.flip(shape); select()
                }
            }
            icon("xmark.circle", label: "Remove selected piece", id: "tiny-shape-remove") {
                remove(piece)
            }
            .disabled(!session.entries.contains(piece))
        }
        .disabled(session.completed)
    }

    private func icon(_ symbol: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold))
                #if os(tvOS)
                .frame(maxWidth:.infinity,minHeight:64)
                #else
                .frame(maxWidth: .infinity, minHeight: puzzle.calibratedRecipe != nil ? 44 : 18)
                #endif
                .background(Color.gray.opacity(0.18), in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        #if os(tvOS)
        .focused($focus,equals:id)
        .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(focus==id ? Color.white:Color.clear,lineWidth:3))
        #endif
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private func shapeIcon(_ shape: [GridPoint], color: Color) -> some View {
        Canvas { ctx, bounds in
            let rows = (shape.map(\.row).max() ?? 0) + 1
            let cols = (shape.map(\.column).max() ?? 0) + 1
            let u = min(bounds.width / CGFloat(cols), bounds.height / CGFloat(rows))
            let dx = (bounds.width - CGFloat(cols) * u) / 2
            let dy = (bounds.height - CGFloat(rows) * u) / 2
            for s in shape {
                let rect = CGRect(x: dx + CGFloat(s.column) * u, y: dy + CGFloat(s.row) * u,
                                  width: max(1, u - 0.6), height: max(1, u - 0.6))
                ctx.fill(Path(roundedRect: rect, cornerRadius: 0.8), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}
