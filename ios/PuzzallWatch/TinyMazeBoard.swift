import PuzzallKit
import SwiftUI

/// Shared native maze artwork. The phone-independent Watch and TV render
/// the same public walls and actual literal drawn edges; their inputs differ.
struct TinyMazeArtwork: View {
    let session:GameSession
    let side:CGFloat
    var preview:Set<MazeEdge>=[]
    private var n:Int { session.puzzle.size }
    private var cell:CGFloat { max(1,side/CGFloat(n)) }
    private var layout:[Int] { session.puzzle.layout ?? [] }
    private func center(_ i:Int)->CGPoint {
        CGPoint(x:(CGFloat(i%n)+0.5)*cell,y:(CGFloat(i/n)+0.5)*cell)
    }
    var body:some View {
        ZStack(alignment:.topLeading) {
            RoundedRectangle(cornerRadius:6).fill(Color.black.opacity(0.8))
            Canvas { ctx,_ in
                var path=Path()
                for edge in session.mazeEdges.union(preview) {
                    path.move(to:center(edge.from));path.addLine(to:center(edge.to))
                }
                ctx.stroke(path,with:.color(.mint),style:StrokeStyle(lineWidth:max(2,cell*0.3),lineCap:.round,lineJoin:.round))
                var walls=Path()
                for i in layout.indices {
                    let x=CGFloat(i%n)*cell,y=CGFloat(i/n)*cell
                    if layout[i]&1==0 {walls.move(to:CGPoint(x:x,y:y));walls.addLine(to:CGPoint(x:x+cell,y:y))}
                    if layout[i]&8==0 {walls.move(to:CGPoint(x:x,y:y));walls.addLine(to:CGPoint(x:x,y:y+cell))}
                    if i/n==n-1,layout[i]&4==0 {walls.move(to:CGPoint(x:x,y:y+cell));walls.addLine(to:CGPoint(x:x+cell,y:y+cell))}
                    if i%n==n-1,layout[i]&2==0 {walls.move(to:CGPoint(x:x+cell,y:y));walls.addLine(to:CGPoint(x:x+cell,y:y+cell))}
                }
                ctx.stroke(walls,with:.color(.white.opacity(0.85)),style:StrokeStyle(lineWidth:max(1.5,cell*0.07),lineCap:.round))
            }
            if let entrance=(0..<n).map({$0*n}).first(where:{layout.indices.contains($0)&&layout[$0]&8 != 0}) {
                Image(systemName:"arrow.right").font(.system(size:cell*0.4,weight:.bold)).foregroundStyle(.mint).position(center(entrance))
            }
            if let exit=(0..<n).map({$0*n+n-1}).first(where:{layout.indices.contains($0)&&layout[$0]&2 != 0}) {
                Image(systemName:"flag.checkered").font(.system(size:cell*0.4,weight:.bold)).foregroundStyle(.yellow).position(center(exit))
            }
        }.frame(width:side,height:side).allowsHitTesting(false).accessibilityHidden(true)
    }
}

#if !os(tvOS)
/// Actual miniature Maze: visible generated walls, literal edges, swipe-only drawing,
/// and tap-only removal. The very same MazePath tracer is used on the iPhone.
struct TinyMazeBoard: View {
    let session: GameSession
    let side: CGFloat
    var drawingEnabled = true
    let action: (CanonicalBoardAction, TimeInterval) -> Void

    @State private var points: [MazePoint] = []
    @State private var started: ContinuousClock.Instant?
    @State private var invalidated = false
    @GestureState private var dragging = false

    private var puzzle: Puzzle { session.puzzle }
    private var n: Int { puzzle.size }
    private var cell: CGFloat { max(1, side / CGFloat(n)) }
    private var layout: [Int] { puzzle.layout ?? [] }
    private var entrance: Int? { (0..<n).map { $0 * n }.first { layout.indices.contains($0) && layout[$0] & 8 != 0 } }
    private var exit: Int? { (0..<n).map { $0 * n + n - 1 }.first { layout.indices.contains($0) && layout[$0] & 2 != 0 } }

    var body: some View {
        ZStack(alignment: .topLeading) {
            let traced=MazePath.trace(points,in:puzzle)
            TinyMazeArtwork(session:session,side:side,preview:Set(zip(traced,traced.dropFirst()).map{MazeEdge($0.0,$0.1)}))
            ForEach(0..<(n * n), id: \.self) { i in
                Color.clear.frame(width: cell, height: cell)
                    .offset(x: CGFloat(i % n) * cell, y: CGFloat(i / n) * cell)
                    .accessibilityElement()
                    .accessibilityLabel(label(i))
                    .accessibilityIdentifier("tiny-maze-cell-\(i)")
                    .accessibilityActions {
                        if !session.completed && drawingEnabled {
                            ForEach(MazePath.neighbors(of: i, in: puzzle), id: \.self) { next in
                                let edge = MazeEdge(i, next)
                                if session.mazeEdges.contains(edge) {
                                    Button("Remove " + direction(i, next)) { action(.mazeRemove(edge), 0) }
                                } else {
                                    Button("Draw " + direction(i, next)) { action(.mazeDraw(cells: [i, next]), 0) }
                                }
                            }
                        }
                    }
            }
        }
        .frame(width: side, height: side)
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Maze board")
        .accessibilityIdentifier("tiny-maze-board")
        .gesture(DragGesture(minimumDistance: 0)
            .updating($dragging) { _, state, _ in state = true }
            .onChanged { value in
                guard drawingEnabled,!session.completed, !invalidated else { return }
                if points.isEmpty { started = ContinuousClock().now; points.append(point(value.startLocation)) }
                if points.count < 8192 { points.append(point(value.location)) }
            }
            .onEnded { value in
                guard drawingEnabled,!session.completed, !invalidated, let first = points.first else { reset(); return }
                if points.count < 8192 { points.append(point(value.location)) }
                let moved = points.contains { hypot($0.x - first.x, $0.y - first.y) * Double(cell) >= 5 }
                let duration = started.map { start in
                    let d = start.duration(to: ContinuousClock().now).components
                    return max(0, Double(d.seconds) + Double(d.attoseconds) / 1e18)
                } ?? 0
                let traced = MazePath.trace(points, in: puzzle)
                reset()
                if moved, traced.count >= 2 { action(.mazeDraw(cells: traced), duration) }
                else if !moved, let edge = MazePath.edge(at: point(value.startLocation), drawn: session.mazeEdges, in: puzzle) {
                    action(.mazeRemove(edge), 0)
                }
            }, including: drawingEnabled ? .all : .none)
        .onChange(of: drawingEnabled) { _, _ in invalidate() }
        .onChange(of: dragging) { _, active in if !active { reset(); invalidated = false } }
        .onChange(of: session.puzzle.id) { _, _ in invalidate() }
        .onChange(of: session.history) { _, _ in invalidate() }
        .onDisappear { invalidate() }
    }

    private func center(_ i: Int) -> CGPoint {
        CGPoint(x: (CGFloat(i % n) + 0.5) * cell, y: (CGFloat(i / n) + 0.5) * cell)
    }
    private func point(_ p: CGPoint) -> MazePoint { .init(x: Double(p.x / cell), y: Double(p.y / cell)) }
    private func reset() { points = []; started = nil }
    private func invalidate() { if dragging || !points.isEmpty { invalidated = true }; reset() }
    private func direction(_ i: Int, _ j: Int) -> String {
        switch j - i { case 1: "east"; case -1: "west"; case n: "south"; default: "north" }
    }
    private func label(_ i: Int) -> String {
        var parts = ["Row \(i / n + 1), column \(i % n + 1)"]
        if i == entrance { parts.append("entrance") }
        if i == exit { parts.append("exit") }
        let neighbors = MazePath.neighbors(of: i, in: puzzle)
        parts.append("Open " + neighbors.map { direction(i, $0) }.joined(separator: ", "))
        let drawn = neighbors.filter { session.mazeEdges.contains(MazeEdge(i, $0)) }
        parts.append(drawn.isEmpty ? "No drawn edges" : "Drawn " + drawn.map { direction(i, $0) }.joined(separator: ", "))
        return parts.joined(separator: ", ")
    }
}

#endif
