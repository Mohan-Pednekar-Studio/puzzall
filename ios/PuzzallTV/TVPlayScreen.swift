import PuzzleCore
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

    private var kind: PuzzleKind { session.puzzle.kind }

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
                    Text(session.completed ? "Solved in \(timeText)" : timeText)
                        .font(.title2.monospacedDigit())
                        .foregroundStyle(session.completed ? Color.green : Color.white)
                }
                if kind.usesNumberPad { keypad }
                if !session.completed {
                    Button {
                        var next = session
                        _ = next.undo()
                        session = next
                    } label: {
                        Label(session.nextUndoPenaltySeconds > 0 ? "Undo, adds \(session.nextUndoPenaltySeconds)s" : "Undo",
                              systemImage: "arrow.uturn.backward")
                    }
                    .disabled(!session.canUndo || paused)
                }
                Button("How to play") {
                    if ClockStart.isRunning(session) && !session.completed { paused = true }
                    showRules = true
                }
                Button("New puzzle", action: newPuzzle)
                Button("All puzzles", action: leave)
            }
            .frame(width: 560)
            .focusSection()
        }
        // The remote's Play/Pause steps to the next number without leaving the board.
        .onPlayPauseCommand {
            guard kind.usesNumberPad else { return }
            let symbols = session.puzzle.symbols
            if let index = symbols.firstIndex(of: armed) { armed = symbols[(index + 1) % symbols.count] }
        }
        .onExitCommand(perform: leave)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active && !session.completed && ClockStart.isRunning(session) { paused = true }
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
                ForEach(kind.rules, id: \.self) { line in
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
                        Text("\(value)")
                            .font(.title3.bold().monospacedDigit())
                            .foregroundStyle(value == armed ? kind.color : Color.primary)
                            .underline(value == armed)
                            .frame(maxWidth: .infinity)
                    }
                    .accessibilityValue(value == armed ? "Selected" : "")
                }
            }
            Text("Play/Pause changes the number").font(.caption).foregroundStyle(.secondary)
        }
    }

    private var timeText: String {
        let total = Int(min(max(0, session.effectiveElapsed), 359_999))
        return "\(total / 60):\(String(format: "%02d", total % 60))"
    }

    private func press(_ cell: Int) {
        var next = session
        if kind.usesNumberPad {
            _ = next.set(cell, to: next.entries[cell] == armed ? nil : armed)
        } else {
            // A press marks, a second press crosses out, a third clears, as on iPhone.
            _ = next.cycle(cell, order: [nil, 1, 0])
        }
        session = next
    }
}
