import PuzzallKit
import SwiftUI

/// Actual region boundaries and visible native focus targets. All edits are
/// forwarded as whole-region commands to GameSession and the neutral engine.
struct TVMapBoard: View {
    let session:GameSession
    let side:CGFloat
    let tap:(Int)->Void
    @FocusState private var focused:Int?
    private var n:Int {session.puzzle.size}
    private var cell:CGFloat {side/CGFloat(n)}
    private var regions:[Int] {session.puzzle.regions}
    static func colour(_ value:Int)->Color {
        switch value {case 1:.pink;case 2:.blue;case 3:.green;default:.yellow}
    }
    static func colourName(_ value:Int)->String {
        switch value {case 1:"Pink";case 2:"Blue";case 3:"Green";default:"Gold"}
    }
    static func colourSymbol(_ value:Int)->String {
        switch value {case 1:"circle.fill";case 2:"triangle.fill";case 3:"square.fill";default:"diamond.fill"}
    }
    var body:some View {
        ZStack(alignment:.topLeading) {
            ForEach(0..<session.puzzle.cellCount,id:\.self){i in
                let value=session.entries[i]
                Button{tap(i)}label:{
                    ZStack {
                        Rectangle().fill(value.map{Self.colour($0).opacity(0.7)} ?? Color.gray.opacity(0.25))
                        if let value {Image(systemName:Self.colourSymbol(value)).foregroundStyle(Color.black).font(.title3)}
                        if session.conflicts.contains(i){Rectangle().strokeBorder(.red,lineWidth:4)}
                        if let focused,regions.indices.contains(focused),regions[focused]==regions[i] {
                            Rectangle().strokeBorder(.white,lineWidth:3)
                        }
                    }.frame(width:cell,height:cell)
                }.buttonStyle(.plain)
                    .focused($focused,equals:i)
                    .disabled(session.completed || session.isGiven(i))
                    .position(x:(CGFloat(i%n)+0.5)*cell,y:(CGFloat(i/n)+0.5)*cell)
                    .accessibilityLabel("Region \(regions[i]+1), row \(i/n+1), column \(i%n+1), \(value.map(Self.colourName) ?? "empty")")
            }
            Path { path in
                for i in regions.indices {
                    let x=CGFloat(i%n)*cell,y=CGFloat(i/n)*cell
                    if i%n==n-1 || regions[i] != regions[i+1] {
                        path.move(to:CGPoint(x:x+cell,y:y));path.addLine(to:CGPoint(x:x+cell,y:y+cell))
                    }
                    if i/n==n-1 || regions[i] != regions[i+n] {
                        path.move(to:CGPoint(x:x,y:y+cell));path.addLine(to:CGPoint(x:x+cell,y:y+cell))
                    }
                }
            }.stroke(.white.opacity(0.9),lineWidth:4).allowsHitTesting(false)
            Rectangle().strokeBorder(.white.opacity(0.9),lineWidth:4).allowsHitTesting(false)
        }.frame(width:side,height:side).accessibilityLabel("Map colouring")
    }
}

/// Native remote interaction: select either endpoint, then its public
/// connected neighbour. Each press issues exactly one literal edge edit.
struct TVMazeBoard:View {
    let session:GameSession
    let side:CGFloat
    let edit:(MazeEdge)->Void
    @State private var selected:Int?
    @FocusState private var focused:Int?
    private var n:Int {session.puzzle.size}
    private var cell:CGFloat {side/CGFloat(n)}
    private func name(_ i:Int)->String {"Row \(i/n+1), column \(i%n+1)"}
    var body:some View {
        VStack(spacing:8) {
            ZStack(alignment:.topLeading) {
                TinyMazeArtwork(session:session,side:side)
                ForEach(0..<session.puzzle.cellCount,id:\.self){i in
                    let neighbours=MazePath.neighbors(of:i,in:session.puzzle)
                    Button {
                        if let from=selected,MazePath.isOpen(MazeEdge(from,i),in:session.puzzle) {
                            edit(MazeEdge(from,i));selected=i
                        } else {selected=selected==i ? nil:i}
                    }label:{
                        RoundedRectangle(cornerRadius:5)
                            .strokeBorder(selected==i ? Color.mint:focused==i ? Color.white:Color.clear,lineWidth:3)
                            .background(Color.white.opacity(focused==i ? 0.15:0.001))
                            .frame(width:cell,height:cell)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).focused($focused,equals:i)
                        .disabled(session.completed)
                        .position(x:(CGFloat(i%n)+0.5)*cell,y:(CGFloat(i/n)+0.5)*cell)
                        .accessibilityLabel(name(i)+", open to "+neighbours.map(name).joined(separator:", "))
                        .accessibilityValue((selected==i ? "Selected, ":"")+"traced "+neighbours.filter{session.mazeEdges.contains(MazeEdge(i,$0))}.map(name).joined(separator:", "))
                }
            }.frame(width:side,height:side)
            Text(selected.map{name($0)+" selected. Choose an open neighbour."} ?? "Choose a cell, then an open neighbour.").font(.caption)
        }.onChange(of:session.puzzle.id){_,_ in selected=nil}
    }
}
