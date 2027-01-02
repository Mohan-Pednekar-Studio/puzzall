import PuzzallKit
import SwiftUI

@main
struct PuzzallTVApp: App {
    var body: some Scene {
        WindowGroup { TVRootView() }
    }
}

struct TVRootView: View {
    #if PUZZALL_DEV_MODE
    @AppStorage("tv-internal-practice-v1") private var saved=Data()
    @AppStorage("tv-internal-level-v1") private var levelName=Difficulty.beginner.rawValue
    @AppStorage("tv-game-v1") private var priorReleasedSave=Data()
    #else
    @AppStorage("tv-game-v1") private var saved=Data()
    @AppStorage("tv-level-v1") private var levelName=Difficulty.beginner.rawValue
    #endif
    private var loadBytes:Data {
        #if PUZZALL_DEV_MODE
        saved.isEmpty ? priorReleasedSave:saved
        #else
        saved
        #endif
    }
    @State private var game: GameSession?
    @State private var onBoard = false
    @State private var loaded = false
    @State private var pending: PuzzleKind?
    @State private var selection: PuzzleKind = .sudoku
    @State private var generating = false
    @State private var generationID: UUID?
    @State private var generationTask: Task<Void,Never>?
    @State private var error: String?
    @State private var savedUnreadable = false

    private var level: Difficulty {
        let allowed = TVCatalogue.levels(for: selection)
        let stored = Difficulty(rawValue: levelName) ?? .beginner
        return allowed.contains(stored) ? stored : (allowed.first ?? .beginner)
    }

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
        .onDisappear { generationID = nil; generationTask?.cancel(); generationTask = nil; generating = false }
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
        ScrollView {
            VStack(spacing: 24) {
                Text("Puzzall").font(.largeTitle.bold())
                if let game, !game.completed {
                    Button("Resume \(game.puzzle.kind.displayName)") { onBoard = true }
                        .disabled(generating)
                }
                HStack(spacing: 24) {
                    ForEach(TVCatalogue.levels(for: selection)) { option in
                        Button {
                            levelName = option.rawValue
                        } label: {
                            Label(option.displayName, systemImage: option == level ? "checkmark.circle.fill" : "circle")
                        }
                        .accessibilityValue(option == level ? "Selected" : "")
                    }
                }
                .focusSection()
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 24), count: 3), spacing: 22) {
                    ForEach(TVCatalogue.kinds) { kind in
                        Button {
                            selection = kind
                            levelName = level.rawValue
                        } label: {
                            HStack(spacing: 18) {
                                Image(systemName: kind.symbol)
                                    .font(.system(size: 46))
                                    .foregroundStyle(kind.color)
                                Text(kind.displayName).font(.headline)
                                Spacer(minLength: 0)
                                if kind == selection { Image(systemName: "checkmark.circle.fill") }
                            }
                            .padding(18)
                        }
                        .buttonStyle(.card)
                        .accessibilityValue(kind == selection ? "Selected" : "")
                    }
                }
                .focusSection()
                Button("Start \(selection.displayName)") { choose(selection) }
                    .disabled(generating)
                if generating { ProgressView("Preparing your puzzle…") }
                if let error { Text(error).foregroundStyle(.orange) }
            }
            .padding(38)
            .disabled(generating)
        }
    }

    private func choose(_ kind: PuzzleKind) {
        guard !generating else { return }
        selection = kind
        if savedUnreadable || game.map({ !$0.completed }) == true { pending = kind }
        else { start(kind) }
    }

    private func start(_ kind: PuzzleKind) {
        guard !generating, TVCatalogue.kinds.contains(kind) else { return }
        selection = kind
        let chosenLevel = level
        let seed = UInt64.random(in:1...UInt64.max)
        let id=UUID()
        generationID=id; generating=true; error=nil; onBoard=false
        generationTask=Task {
            let puzzle = await Task.detached(priority:.userInitiated) {
                CalibratedPuzzleGenerator.generate(kind:kind,difficulty:chosenLevel,seed:seed)
            }.value
            guard !Task.isCancelled, generationID==id else { return }
            generationID=nil; generationTask=nil; generating=false
            guard let puzzle else {
                error="Could not prepare this difficulty. Your previous puzzle is unchanged."
                onBoard=false
                return
            }
            game=GameSession(puzzle:puzzle)
            savedUnreadable=false
            persist()
            onBoard=true
        }
    }

    /// The save is read once, and only a puzzle that still checks out is offered again.
    /// It opens on the menu: a clock never starts by itself.
    private func load() {
        guard !loaded else { return }
        loaded = true
        guard !loadBytes.isEmpty else { return }
        guard let session = try? JSONDecoder().decode(GameSession.self, from: loadBytes),
              TVCatalogue.kinds.contains(session.puzzle.kind),
              session.entries.count == session.puzzle.cellCount,
              PuzzleValidator.validate(session.puzzle).isValid,
              TVCatalogue.validSpecialSession(session) else {
            savedUnreadable=true;error="Saved puzzle could not open. It has not been replaced."
            return
        }
        game = session
        selection = session.puzzle.kind
        levelName = TVCatalogue.levels(for:selection).contains(session.puzzle.difficulty)
            ? session.puzzle.difficulty.rawValue : level.rawValue
    }

    private func persist() {
        if let game, let data = try? JSONEncoder().encode(game) { saved = data }
    }
}
