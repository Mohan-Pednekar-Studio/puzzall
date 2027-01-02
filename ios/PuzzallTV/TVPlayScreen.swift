import PuzzallKit
import SwiftUI

/// The board on the left, the remote's tools on the right.
struct TVPlayScreen: View {
    @Binding var session: GameSession
    let leave: () -> Void
    let newPuzzle: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    /// The number a press puts in a square.
    @State private var armed = 1
    /// An interrupted clock waits for Resume, with the board hidden.
    @State private var paused = false
    @State private var showRules = false
    @State private var moveSource: Int?

    private var kind: PuzzleKind { session.puzzle.kind }

    /// The shared rules speak of tapping and of a cross mode; here the remote presses squares.
    private var rules: [String] {
        switch kind {
        case .nonogram, .queens:
            Array(kind.rules.dropLast()) + [kind == .queens
                ? "Press a square for a queen, again to cross it out, and once more to clear it. Crosses are only notes."
                : "Press a square to fill it, again to cross it out, and once more to clear it. Crosses are only notes."]
        case .takuzu:
            kind.rules + ["Press a square to cycle sun, moon and blank."]
        case .lightUp:
            kind.rules + ["Press a white square to cycle lamp, cross and blank. The numbered walls cannot be changed."]
        case .loneNumbers:
            kind.rules + ["Press a square to cycle shade, keep and blank."]
        default:
            kind.rules
        }
    }

    /// A running clock stops and hides the board until Resume.
    private func pauseIfRunning() {
        if !session.completed && ClockStart.isRunning(session) { paused = true }
    }

    private var ticking: Bool {
        scenePhase == .active && !paused && !showRules && !session.completed && ClockStart.isRunning(session)
    }

    var body: some View {
        HStack(spacing: 80) {
            Group {
                if paused {
                    VStack(spacing: 30) {
                        Text("Paused").font(.title2.bold())
                        Button("Resume") { paused = false }
                    }
                } else if kind == .maze {
                    TVMazeBoard(session:session,side:760,edit:pressMaze)
                } else if kind == .shapeFit {
                    TinyShapeBoard(session:session,size:CGSize(width:860,height:760),place:placeShape,remove:removeShape,select:{})
                } else if kind == .mapColouring {
                    TVMapBoard(session:session,side:760,tap:press)
                } else if kind.isMoveBased {
                    TinyMoveBoard(game:session,size:CGSize(width:760,height:760),selection:moveSource,tap:pressMove)
                } else if TVCatalogue.usesSharedNumberBoard(kind) {
                    NumberGridBoard(session:session,selected:nil,conflicts:session.conflicts,highlightPeers:false,onTap:press)
                } else {
                    TVBoard(session: session, press: press)
                }
            }
            .frame(width: 900, height: 900)
            .focusSection()

            VStack(spacing: 30) {
                VStack(spacing: 8) {
                    Text(kind.displayName).font(.title3.bold()).foregroundStyle(kind.color)
                    Text(session.puzzle.difficulty.displayName).font(.callout).foregroundStyle(.secondary)
                    if kind == .magicSquare, let total=session.puzzle.magicConstant {
                        Text("Line total \(total)").font(.callout).accessibilityLabel("Each line totals \(total)")
                    }
                    Text(session.completed ? "Solved in \(timeText)" : timeText)
                        .font(.title2.monospacedDigit())
                        .foregroundStyle(session.completed ? Color.green : Color.white)
                }
                if kind.isMoveBased {
                    Text(session.movesLeft.map { "\($0) moves left" } ?? "\(session.movesMade) moves")
                        .font(.callout.monospacedDigit())
                    if session.isStuck && !session.completed { Text("No moves left. Undo to try again.").foregroundStyle(.secondary) }
                }
                if kind == .mapColouring {
                    ScrollView { mapPalette }.frame(maxHeight:420)
                } else if kind.usesNumberPad { ScrollView { keypad }.frame(maxHeight:420) }
                if !session.completed {
                    Button {
                        var next = session
                        _ = next.undo()
                        moveSource=nil
                        session = next
                    } label: {
                        Label(session.nextUndoPenaltySeconds > 0 ? "Undo, adds \(session.nextUndoPenaltySeconds)s" : "Undo",
                              systemImage: "arrow.uturn.backward")
                    }
                    .disabled(!session.canUndo || paused)
                }
                Button("How to play") {
                    pauseIfRunning()
                    showRules = true
                }
                Button("New puzzle") {
                    // The question about replacing it must not cost time.
                    pauseIfRunning()
                    newPuzzle()
                }
                Button("All puzzles", action: leave)
            }
            .frame(width: 560)
            .focusSection()
        }
        // The remote's Play/Pause steps to the next number without leaving the board.
        .onPlayPauseCommand {
            if kind == .mapColouring { armed=(armed+1)%5;return }
            guard kind.usesNumberPad else { return }
            let symbols = session.puzzle.symbols
            if let index = symbols.firstIndex(of: armed) { armed = symbols[(index + 1) % symbols.count] }
        }
        .onExitCommand(perform: leave)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { pauseIfRunning() }
        }
        .task(id: ticking) {
            guard ticking else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                guard !Task.isCancelled, ticking else { return }
                var next = session
                next.elapsed += 1
                session = next
            }
        }
        .fullScreenCover(isPresented: $showRules) {
            VStack(alignment: .leading, spacing: 30) {
                Text("How to play \(kind.displayName)").font(.title2.bold())
                ForEach(rules, id: \.self) { line in
                    Text(line).font(.body).fixedSize(horizontal: false, vertical: true)
                }
                Button("Got it") { showRules = false }
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: 1200)
            .padding(80)
        }
    }

    private var keypad: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(session.puzzle.symbols, id: \.self) { value in
                    Button {
                        armed = value
                    } label: {
                        // The label keeps the button's own colour, readable focused or not.
                        Label("\(value)", systemImage: value == armed ? "checkmark" : "circle.fill")
                            .labelStyle(TVDigitStyle(selected: value == armed))
                            .frame(maxWidth: .infinity)
                    }
                    .accessibilityValue(value == armed ? "Selected" : "")
                }
            }
            Text("Play/Pause changes the number").font(.caption).foregroundStyle(.secondary)
        }
    }

    private var mapPalette:some View {
        VStack(spacing:10) {
            ForEach(session.puzzle.symbols,id:\.self) { value in
                Button {armed=value} label:{
                    Label(TVMapBoard.colourName(value),systemImage:TVMapBoard.colourSymbol(value))
                        .foregroundStyle(TVMapBoard.colour(value))
                }.accessibilityValue(value==armed ? "Selected":"")
            }
            Button("Clear region"){armed=0}.accessibilityValue(armed==0 ? "Selected":"")
        }
    }

    private func pressMaze(_ edge:MazeEdge) {
        guard !paused,!session.completed else{return}
        var next=session
        let changed=next.mazeEdges.contains(edge) ? next.removeMaze(edge) : next.drawMaze([edge.from,edge.to])
        if changed {session=next}
    }
    private func placeShape(_ piece:Int,_ shape:[GridPoint],_ anchor:Int) {
        guard !paused,!session.completed else{return}
        var next=session
        if TinyShapeFit.place(piece:piece,shape:shape,anchor:anchor,session:&next){session=next}
    }
    private func removeShape(_ piece:Int) {
        guard !paused,!session.completed else{return}
        var next=session
        if TinyShapeFit.remove(piece:piece,session:&next){session=next}
    }

    private var timeText: String {
        let total = Int(min(max(0, session.effectiveElapsed), 359_999))
        return "\(total / 60):\(String(format: "%02d", total % 60))"
    }

    private func pressMove(_ target:Int) {
        guard !paused,!session.completed else { return }
        let legal=session.legalMoves
        let action: PuzzleMove?
        if kind == .sowing || kind == .storehouseSowing || kind == .slidingTiles {
            action=legal.first { $0.from==target }
        } else if let source=moveSource,let exact=legal.first(where:{$0.from==source && $0.to==target}) {
            action=exact
        } else {
            if moveSource==target {moveSource=nil}
            else if legal.contains(where:{$0.from==target}) {moveSource=target}
            return
        }
        var next=session
        guard let action,next.make(action) else{return}
        moveSource=nil
        session=next
    }

    private func press(_ cell: Int) {
        var next = session
        if kind == .mapColouring {
            _ = next.setRegion(of:cell,to:armed==0 ? nil:armed)
        } else if kind.usesNumberPad {
            _ = next.set(cell, to: next.entries[cell] == armed ? nil : armed)
        } else {
            // A press marks, a second press crosses out, a third clears, as on iPhone.
            _ = next.cycle(cell, order: [nil, 1, 0])
        }
        session = next
    }
}

/// A digit with a tick under it when it is the one a press places.
private struct TVDigitStyle: LabelStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 2) {
            configuration.title.font(.title3.bold().monospacedDigit())
            configuration.icon.font(.caption2).opacity(selected ? 1 : 0)
        }
    }
}
