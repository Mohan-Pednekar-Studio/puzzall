import PuzzleCore
import SwiftUI

@main
struct PuzzallTVApp: App {
    var body: some Scene {
        WindowGroup { TVRootView() }
    }
}

/// What Apple TV plays: the starter puzzles that work with a Siri Remote (move to a square,
/// press to fill it), at the levels that are free on every device. Practice only: it has its
/// own save, and no streak, Photons, hints or ranking, so nothing here gives an edge.
enum TVCatalogue {
    static let kinds: [PuzzleKind] = [.sudoku, .latinSquare, .queens, .nonogram]
    static let levels: [Difficulty] = [.beginner, .easy, .medium]
}

struct TVRootView: View {
    @AppStorage("tv-game-v1") private var saved = Data()
    @AppStorage("tv-level-v1") private var levelName = Difficulty.beginner.rawValue
    @State private var game: GameSession?
    @State private var onBoard = false
    @State private var loaded = false
    @State private var pending: PuzzleKind?

    private var level: Difficulty { Difficulty(rawValue: levelName) ?? .beginner }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.13, green: 0.07, blue: 0.30), Color(red: 0.02, green: 0.02, blue: 0.08)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            if onBoard, let current = game {
                TVPlayScreen(
                    session: Binding(get: { game ?? current }, set: { game = $0; persist() }),
                    leave: { onBoard = false },
                    newPuzzle: { choose(current.puzzle.kind) })
                    // A new puzzle starts with its own selection and focus.
                    .id(current.puzzle.id)
            } else {
                menu
            }
        }
        // Dark always; no forced text colour, so a focused button's label stays readable.
        .preferredColorScheme(.dark)
        .onAppear(perform: load)
        .confirmationDialog("Replace unfinished puzzle?", isPresented: Binding(
            get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible) {
            Button("Start new", role: .destructive) {
                if let kind = pending { start(kind) }
                pending = nil
            }
            Button("Cancel", role: .cancel) { pending = nil }
        }
    }

    private var menu: some View {
        VStack(spacing: 44) {
            Text("Puzzall").font(.largeTitle.bold())
            if let game, !game.completed {
                Button("Resume \(game.puzzle.kind.displayName)") { onBoard = true }
            }
            HStack(spacing: 30) {
                ForEach(TVCatalogue.levels) { option in
                    Button {
                        levelName = option.rawValue
                    } label: {
                        Label(option.displayName, systemImage: option == level ? "checkmark.circle.fill" : "circle")
                    }
                    .accessibilityValue(option == level ? "Selected" : "")
                }
            }
            .focusSection()
            HStack(spacing: 40) {
                ForEach(TVCatalogue.kinds) { kind in
                    Button { choose(kind) } label: {
                        VStack(spacing: 18) {
                            Image(systemName: kind.symbol)
                                .font(.system(size: 80))
                                .foregroundStyle(kind.color)
                            Text(kind.displayName).font(.headline)
                            Text(kind.tagline)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(3, reservesSpace: true)
                        }
                        .frame(width: 320)
                        .padding(30)
                    }
                    .buttonStyle(.card)
                }
            }
            .focusSection()
        }
    }

    private func choose(_ kind: PuzzleKind) {
        if let game, !game.completed { pending = kind }
        else { start(kind) }
    }

    private func start(_ kind: PuzzleKind) {
        game = GameSession(puzzle: PuzzleGenerator.random(kind: kind, difficulty: level))
        persist()
        onBoard = true
    }

    /// The save is read once, and only a puzzle that still checks out is offered again.
    /// It opens on the menu: a clock never starts by itself.
    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let session = try? JSONDecoder().decode(GameSession.self, from: saved),
              TVCatalogue.kinds.contains(session.puzzle.kind),
              session.entries.count == session.puzzle.cellCount,
              PuzzleValidator.validate(session.puzzle).isValid else { return }
        game = session
    }

    private func persist() {
        if let game, let data = try? JSONEncoder().encode(game) { saved = data }
    }
}
