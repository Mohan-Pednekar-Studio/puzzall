import PuzzallKit
import SwiftUI

/// One public solo screen family; no full tabs, wallet, ranking or provider routes.
struct PublicSoloRoot: View {
    let store: PublicSoloStore
    let windowedPractice: Bool
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("puzzall.windowed.practice.seenRules.v1") private var seenRules = ""
    @State private var presentedRules: PuzzleKind?
    @State private var generationTask: Task<Void, Never>?
    @State private var generationID: UUID?
    @State private var choosing: Bool
    @State private var kind: PuzzleKind = .sudoku
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @State private var level: Difficulty = .beginner
    @State private var replacement = false
    @State private var restarting = false
    @State private var selected: Int?
    @State private var notes = false
    @State private var brush = 1
    @State private var shapeRotation = 0
    @State private var shapeFlipped = false
    @State private var paintCells: [Int] = []
    @State private var paintValue: Int?
    @State private var mazeGesture: UUID?

    init(store: PublicSoloStore, windowedPractice: Bool = false) {
        self.store = store
        self.windowedPractice = windowedPractice
        _choosing = State(initialValue: store.session == nil)
        _kind = State(initialValue: store.session?.puzzle.kind ?? .sudoku)
        _level = State(initialValue: store.session?.puzzle.difficulty ?? .beginner)
    }
    private var levels: [Difficulty] { CalibratedPuzzleGenerator.availableDifficulties(for: kind) }
    private var controlsLocked: Bool { store.blocked || store.busy || store.session?.completed != false || (windowedPractice && scenePhase == .background) }
    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 12) {
                    let headerLayout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                    headerLayout {
                        Image("BrandWordmarkRoman").resizable().scaledToFit().frame(maxWidth: 150, maxHeight: 44).accessibilityLabel("Puzzall")
                        if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
                        Text("\(store.solved) solved").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).accessibilityIdentifier("public-solo-solved")
                    }
                    if let error = store.error { Text(error).font(.footnote).foregroundStyle(.orange).accessibilityIdentifier("public-solo-error") }
                    if choosing || store.session == nil { picker }
                    else if let session = store.session { game(session, wide: geometry.size.width >= (windowedPractice ? 860 : 700) && (!windowedPractice || geometry.size.width > geometry.size.height) && !textSize.isAccessibilitySize) }
                    Text(windowedPractice ? "Untimed internal practice. Progress stays on this device; no rewards or rankings." : "Solo play. Progress stays on this device.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .frame(maxWidth: windowedPractice ? 1280 : 1080)
                .frame(maxWidth: .infinity)
            }
            #if !os(macOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
        }
        .background(LinearGradient(colors: [Theme.spaceTop, Theme.space], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .tint(Theme.difficultyTint)
        .onAppear { if windowedPractice { presentFirstRulesIfNeeded() } }
        .onChange(of: choosing) { _, _ in if windowedPractice { presentFirstRulesIfNeeded() } }
        .onChange(of: scenePhase) { _, phase in
            guard windowedPractice else { return }
            if phase == .background { suspendPractice() }
            if phase == .active { presentFirstRulesIfNeeded() }
        }
        .onDisappear { if windowedPractice { suspendPractice() } }
        .sheet(item: $presentedRules) { puzzle in
            VStack(alignment: .leading, spacing: 16) {
                Text("How to play · \(puzzle.displayName)").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                ScrollView { ruleContent(puzzle) }
                Button("Done") {
                    var seen = Set(seenRules.split(separator: "|").map(String.init))
                    seen.insert(puzzle.rawValue)
                    seenRules = seen.sorted().joined(separator: "|")
                    presentedRules = nil
                }.buttonStyle(.borderedProminent).accessibilityIdentifier("windowed-rules-done")
            }.padding(24).frame(minWidth: 320, idealWidth: 440, minHeight: 260, idealHeight: 380)
            .interactiveDismissDisabled()
        }
        .confirmationDialog("Replace the current unfinished puzzle?", isPresented: $replacement, titleVisibility: .visible) {
            Button("Replace puzzle", role: .destructive) { begin() }
        }
        .confirmationDialog("Restart this puzzle and discard its current moves?", isPresented: $restarting, titleVisibility: .visible) {
            Button("Restart puzzle", role: .destructive) { if store.restart() { clearTools() } }
        }
    }
    private var picker: some View {
        let search = PuzzleCatalogueSearch(query)
        let matches = store.profile.kinds.filter { search.matches([$0.displayName]) }
        return VStack(alignment: .leading, spacing: 14) {
            Text("Choose a puzzle").font(.title3.weight(.semibold))
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Search puzzles", text: $query)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityLabel("Search puzzles")
                    .accessibilityIdentifier("public-solo-search")
                    #if !os(macOS)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    #endif
                    .autocorrectionDisabled()
                    .focused($searchFocused)
                    .onSubmit { searchFocused = false }
                if !query.isEmpty {
                    Button { query = ""; searchFocused = false } label: {
                        Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                    .accessibilityIdentifier("public-solo-search-clear")
                }
            }
            .padding(.leading, 10).padding(.trailing, query.isEmpty ? 10 : 0)
            .frame(minHeight: 44)
            .background(Theme.space, in: RoundedRectangle(cornerRadius: 10))
            .disabled(store.busy || store.blocked)
            if search.isEmpty {
                Picker("Puzzle", selection: $kind) {
                    ForEach(store.profile.kinds) { puzzle in Text(puzzle.displayName).tag(puzzle) }
                }.pickerStyle(.menu).accessibilityIdentifier("public-solo-kind")
                Picker("Difficulty", selection: $level) {
                    ForEach(levels) { difficulty in Text(difficulty.displayName).tag(difficulty) }
                }.pickerStyle(.menu).accessibilityIdentifier("public-solo-level")
                Button("Play") { if let session = store.session, !session.completed { replacement = true } else { begin() } }
                    .buttonStyle(.borderedProminent).frame(maxWidth: .infinity).disabled(store.blocked || store.busy || !levels.contains(level))
                    .accessibilityIdentifier("public-solo-play")
            } else if matches.isEmpty {
                Text("No matching puzzles").foregroundStyle(.secondary)
                    .accessibilityIdentifier("public-solo-search-empty")
            } else {
                // The picker selection stays valid. Searching does not change
                // the selected family or touch a game/save until a real tap.
                ForEach(matches) { puzzle in
                    Button {
                        kind = puzzle
                        query = ""
                        searchFocused = false
                    } label: {
                        HStack {
                            Text(puzzle.displayName)
                            Spacer()
                            Image(systemName: "chevron.right").accessibilityHidden(true)
                        }.frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .disabled(store.busy || store.blocked)
                    .accessibilityIdentifier("public-solo-search-kind-\(puzzle.rawValue)")
                }
            }
            if store.busy { ProgressView("Preparing puzzle…") }
            if store.session != nil { Button("Return to puzzle") { choosing = false; query = ""; clearTools() }.disabled(store.busy) }
            if search.isEmpty && !windowedPractice { rules(kind) }
        }
        .onChange(of: kind) { _, _ in if !levels.contains(level) { level = levels.first ?? .beginner } }
        .frame(maxWidth: 460).padding(14).background(Theme.panel, in: RoundedRectangle(cornerRadius: 18))
    }
    private func begin() {
        let requestedKind = kind, requestedLevel = level
        guard windowedPractice else {
            Task { if await store.start(kind: requestedKind, difficulty: requestedLevel) { clearTools(); choosing = false } }
            return
        }
        guard generationID == nil else { return }
        let id = UUID()
        generationID = id
        generationTask = Task {
            let started = await store.start(kind: requestedKind, difficulty: requestedLevel)
            guard generationID == id, !Task.isCancelled else { return }
            generationID = nil; generationTask = nil
            if started {
                clearTools(); choosing = false
                presentFirstRulesIfNeeded()
            }
        }
    }
    private func suspendPractice() {
        generationTask?.cancel()
        generationTask = nil; generationID = nil
        store.cancelPendingStart()
        replacement = false; restarting = false
        clearTools()
    }
    private func presentFirstRulesIfNeeded() {
        guard !choosing, scenePhase != .background, presentedRules == nil,
              let puzzle = store.session?.puzzle.kind,
              !seenRules.split(separator: "|").contains(Substring(puzzle.rawValue)) else { return }
        presentedRules = puzzle
    }
    private func ruleContent(_ puzzle: PuzzleKind) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(puzzle.rules, id: \.self) { rule in Text(rule).font(.footnote).frame(maxWidth: .infinity, alignment: .leading) }
            if let credit = puzzle.credit { Text(credit).font(.caption).foregroundStyle(.secondary) }
        }
    }
    private func rules(_ puzzle: PuzzleKind) -> some View {
        DisclosureGroup("How to play") {
            ruleContent(puzzle)
        }
    }
    private func game(_ session: GameSession, wide: Bool) -> some View {
        VStack(spacing: 8) {
            let stackedTitle = textSize.isAccessibilitySize || (windowedPractice && !wide)
            let titleLayout = stackedTitle ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            titleLayout {
                VStack(alignment: .leading, spacing: 3) {
                    Text(session.puzzle.kind.displayName).font(.headline)
                    Text(session.puzzle.difficulty.displayName).font(.caption).foregroundStyle(.secondary)
                }
                if windowedPractice {
                    Button("How to play") { presentedRules = session.puzzle.kind }
                        .buttonStyle(.bordered).accessibilityIdentifier("windowed-rules")
                    Button("Restart") { restarting = true }
                        .buttonStyle(.bordered).disabled(controlsLocked).accessibilityIdentifier("windowed-restart")
                }
                if !stackedTitle { Spacer(minLength: 0) }
                Button("Choose puzzle") { choosing = true; clearTools() }.buttonStyle(.bordered).disabled(store.busy)
            }
            if session.completed { Text("Puzzle solved!").font(.title3.weight(.bold)).foregroundStyle(Theme.lineDone).accessibilityIdentifier("public-solo-complete") }
            let gameLayout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 18)) : AnyLayout(VStackLayout(spacing: 8))
            gameLayout {
                board(session).frame(maxWidth: .infinity)
                controls(session).frame(maxWidth: wide ? 340 : .infinity)
            }
        }
    }
    private func board(_ session: GameSession) -> some View {
        let displayed = paintCells.isEmpty ? session : ((try? CanonicalBoardAction.paint(cells: paintCells, value: paintValue).replay(on: session)) ?? session)
        return PuzzleBoard(session: displayed, selected: selected, conflicts: displayed.conflicts,
            onTap: tap, onPaint: collectPaint, onPaintEnd: endPaint, mazeGestureVersion: store.gestureVersion,
            mazeLocked: controlsLocked, onMazeBegin: {
                guard !controlsLocked else { return nil }; let id = UUID(); mazeGesture = id; return id
            }, onMazeCancel: { id in if mazeGesture == id { mazeGesture = nil } }, onMaze: { action, _, id in
                guard mazeGesture == id, !controlsLocked else { return }; mazeGesture = nil; store.perform(action)
            })
            .aspectRatio(1, contentMode: .fit).frame(maxWidth: windowedPractice ? 720 : 540)
            .allowsHitTesting(!controlsLocked).accessibilityIdentifier("public-solo-board")
    }
    private func controls(_ session: GameSession) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if session.puzzle.kind.usesNumberPad {
                NumberPad(session: session, tint: session.puzzle.kind.color, noteMode: notes) { value in enter(value) }
                    .disabled(controlsLocked || selected == nil)
            } else if session.puzzle.kind == .mapColouring {
                ColourTray(colours: session.puzzle.symbols, selected: brush) { brush = $0 }.disabled(controlsLocked)
            } else if session.puzzle.kind == .shapeFit {
                PieceTray(pieces: displayedPieces(session.puzzle.shapePieces), selected: brush, placed: session.completedGroups) { brush = $0; shapeRotation = 0; shapeFlipped = false }.disabled(controlsLocked)
                let rotateLayout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                rotateLayout {
                    Button("Turn piece", systemImage: "rotate.right") { shapeRotation = (shapeRotation + 1) % 4 }
                    Button("Flip piece", systemImage: "arrow.left.and.right") { shapeFlipped.toggle() }
                }.buttonStyle(.bordered).disabled(controlsLocked)
            } else if session.puzzle.kind == .nonogram {
                Picker("Paint mode", selection: $brush) { Text("Fill").tag(1); Text("Cross").tag(0) }.pickerStyle(.segmented).disabled(controlsLocked)
            }
            if let moves = session.movesLeft { Text("Moves left \(moves)").font(.footnote).foregroundStyle(.secondary) }
            if let sum = session.puzzle.magicConstant { Text("Target sum \(sum)").font(.footnote).foregroundStyle(.secondary) }
            let toolsLayout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            toolsLayout {
                Button("Undo") { store.perform(.undo) }.disabled(controlsLocked || !session.canUndo)
                if session.puzzle.kind.usesNumberPad {
                    Button("Erase") { enter(nil) }.disabled(controlsLocked || selected == nil)
                    Button(notes ? "Notes on" : "Notes") { notes.toggle() }.accessibilityAddTraits(notes ? .isSelected : []).disabled(controlsLocked)
                }
                if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
                if !windowedPractice { Button("Restart") { restarting = true }.disabled(controlsLocked) }
            }.buttonStyle(.bordered)
            if !windowedPractice { rules(session.puzzle.kind) }
        }
    }
    private func displayedPieces(_ pieces: [[GridPoint]]) -> [[GridPoint]] {
        pieces.enumerated().map { index, cells in
            guard index + 1 == brush else { return cells }
            let rotated = cells.map { point -> GridPoint in
                var r = point.row, c = shapeFlipped ? -point.column : point.column
                for _ in 0..<shapeRotation { let old = r; r = c; c = -old }
                return GridPoint(r, c)
            }
            let minR = rotated.map(\.row).min() ?? 0, minC = rotated.map(\.column).min() ?? 0
            return rotated.map { GridPoint($0.row - minR, $0.column - minC) }
        }
    }
    private func clearTools() { selected = nil; notes = false; brush = 1; shapeRotation = 0; shapeFlipped = false; paintCells = []; paintValue = nil; mazeGesture = nil }
    private func enter(_ value: Int?) {
        guard let selected, !controlsLocked else { return }
        if notes, let value { store.perform(.note(cell: selected, value: value)) }
        else { store.perform(.set(cell: selected, value: value)) }
    }
    private func tap(_ cell: Int) {
        guard !controlsLocked, let session = store.session, session.entries.indices.contains(cell) || session.puzzle.kind.isMoveBased else { return }
        let kind = session.puzzle.kind
        if kind.isMoveBased {
            let legal = session.legalMoves
            let direct = legal.first { $0.from == cell && (kind == .slidingTiles || $0.to == cell) }
            let arrivals = legal.filter { $0.to == cell }
            if let move = direct ?? legal.first(where: { $0.from == selected && $0.to == cell }) ?? (kind == .pegSolitaire && selected == nil && arrivals.count == 1 ? arrivals.first : nil) {
                selected = nil; store.perform(.move(move))
            } else { selected = selected == cell ? nil : (legal.contains { $0.from == cell } ? cell : nil) }
        } else if kind.usesNumberPad { if !session.isGiven(cell) { selected = cell } }
        else if kind != .maze && !session.isGiven(cell) {
            let old = session.entries[cell]
            let value: Int? = kind == .mapColouring ? (old == brush ? nil : brush) : (old == nil ? 1 : old == 1 ? 0 : nil)
            store.perform(.set(cell: cell, value: value))
        }
    }
    private func collectPaint(_ cell: Int, first: Bool) {
        guard !controlsLocked, let session = store.session, session.entries.indices.contains(cell), !session.isGiven(cell) else { return }
        if first || paintCells.isEmpty { paintCells = []; paintValue = session.entries[cell] == brush ? nil : brush }
        if !paintCells.contains(cell) { paintCells.append(cell) }
    }
    private func endPaint() {
        let cells = paintCells, value = paintValue
        paintCells = []; paintValue = nil
        if !cells.isEmpty, !controlsLocked { store.perform(.paint(cells: cells, value: value)) }
    }
}
