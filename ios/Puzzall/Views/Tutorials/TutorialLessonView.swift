import PuzzleCore
import SwiftUI

/// Build-level feature, not the selected Dev save. Internal testers use the normal save.
enum TutorialAvailability {
    static var isEnabled: Bool {
        #if DEBUG || PUZZALL_DEV_MODE
        true
        #else
        TutorialReleasePolicy.publicEnabled
        #endif
    }
}

/// A full-screen practice board. It deliberately does not mount GameStack, GameModel, the
/// player's Photon shop or a timer. The only real-save write is a proved starter completion.
struct TutorialLessonView: View {
    let kind: PuzzleKind
    let starter: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(ProgressStore.self) private var store
    @Environment(CanonicalSoloAuthority.self) private var authority: CanonicalSoloAuthority?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var lesson: TutorialPractice?
    @State private var input = BoardInput()
    @State private var generation: Int?
    @State private var seed: UInt64?
    @State private var mazeGesture: UUID?
    @State private var mazeVersion = UUID()
    @State private var paintCells: [Int] = []
    @State private var paintTarget: Int?
    @State private var pending = false
    @State private var result: String?
    @State private var claimed = false

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width > 650 && !typeSize.isAccessibilitySize
            let side = wide ? min(geometry.size.width * 0.48, max(180, geometry.size.height - 110), 540)
                : min(max(160, geometry.size.width - 36), max(200, geometry.size.height * 0.52), 520)
            ZStack {
                StarfieldBackground(accent: kind.color)
                VStack(spacing: 12) {
                    header
                    if let lesson {
                        ScrollView {
                            let layout = wide ? AnyLayout(HStackLayout(alignment: .center, spacing: 24))
                                : AnyLayout(VStackLayout(spacing: 16))
                            layout {
                                if wide { board(lesson).frame(width: side, height: side) }
                                VStack(spacing: 14) {
                                    instruction(lesson)
                                    help(lesson)
                                    if !wide { board(lesson).frame(width: side, height: side) }
                                    controls(lesson)
                                    if lesson.isComplete { completion }
                                }
                                .frame(maxWidth: 500)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 18)
                            .padding(.bottom, 18)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    } else {
                        Spacer()
                        ProgressView("Preparing practice…")
                        Spacer()
                    }
                }
                .padding(.top, 8)
            }
        }
        .statusBarHidden()
        .interactiveDismissDisabled(pending)
        .task { await prepare() }
        .onChange(of: store.saveGeneration) { _, _ in dismiss() }
        // Do not attach a container identifier to this view: SwiftUI can
        // propagate it to the close button and visible Photon readout.
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.headline).frame(width: 46, height: 46)
                    .background(Theme.panel, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(pending)
            .accessibilityLabel("Close tutorial")
            .accessibilityIdentifier("tutorial-close")
            VStack(alignment: .leading, spacing: 3) {
                Text(starter ? "First steps" : kind.displayName).font(.headline)
                Text("Guided practice · no clock").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Label("\(lesson?.freePhotons ?? 2)/2", systemImage: "sparkle")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(.cyan)
                .padding(10).background(.cyan.opacity(0.15), in: Capsule())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(lesson?.freePhotons ?? 2) free tutorial Photons; your wallet is unchanged")
                .accessibilityIdentifier("tutorial-practice-photons")
        }
        .padding(.horizontal, 18)
    }

    private func instruction(_ lesson: TutorialPractice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if lesson.isComplete {
                Label("Lesson complete", systemImage: "checkmark.seal.fill").font(.headline).foregroundStyle(.green)
            } else if !lesson.usedHint {
                Text("1 · Find a clue").font(.headline)
                Text("Tap Hint to see where to look. In practice, help costs nothing from your wallet.")
            } else if !lesson.madeMove {
                Text("2 · Try a move").font(.headline)
                Text(controlInstruction)
            } else if lesson.usedCheck && lesson.currentCheckFinding != nil {
                Text("3 · Put the board right").font(.headline)
                Text("Correct the remaining mistakes or Undo before finishing.")
            } else {
                Text("3 · Check your board").font(.headline)
                Text("Tap Check to see whether anything needs correcting. Your move stays yours.")
            }
            if !lesson.isComplete { Text(kind.rules.first ?? kind.tagline).font(.caption).foregroundStyle(.secondary) }
            if let hint = lesson.hint {
                Text(hint.text(at: lesson.hintDepth))
                    .font(.subheadline.weight(.medium)).foregroundStyle(.cyan)
                    .accessibilityIdentifier("tutorial-hint-text")
            }
            if lesson.usedCheck {
                if let finding = lesson.currentCheckFinding {
                    Text("Check found \(finding.count) to reconsider.").foregroundStyle(.orange)
                    if lesson.session.checkIsOpen && !lesson.isComplete {
                        Button("Take back mistakes") { apply(.takeBackMistakes) }.buttonStyle(.bordered)
                    }
                } else {
                    Label("No mistakes detected", systemImage: "checkmark.circle").foregroundStyle(.green)
                }
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .cosmicCard(kind.color, radius: 16)
        // Keep the individual instruction and hint accessibility elements.
    }

    private var controlInstruction: String {
        if kind.usesNumberPad { return "Select a cell, then tap its number below. Try filling a cell the clue helps you decide." }
        switch kind {
        case .maze: return "Swipe through an open passage. Tap a drawn edge to remove it."
        case .nonogram: return "Tap or drag to fill cells; choose Cross to mark empty cells."
        case .shapeFit: return "Choose a piece, then tap or drag to place its squares."
        case .mapColouring: return "Choose a colour, then tap a region."
        case .pegSolitaire: return "Tap a peg, then the empty hole it can jump into."
        case .towerOfHanoi: return "Tap a peg to choose its top disc, then a legal destination."
        case .waterJugs: return "Tap a jug, then another jug to pour."
        case .sowing, .storehouseSowing: return "Tap a pit with seeds to sow them."
        case .slidingTiles: return "Tap a tile next to the empty space to slide it."
        default: return "Tap a square to cycle its symbols. Tap again to change or clear it."
        }
    }

    private func help(_ lesson: TutorialPractice) -> some View {
        HStack(spacing: 10) {
            ToolButton(title: "Hint", symbol: "lightbulb", tint: .cyan) {
                apply(lesson.hint != nil && lesson.hintDepth == .look ? .deepenHint : .hint)
            }
            .disabled(lesson.isComplete || !paintCells.isEmpty || (lesson.usedHint && (lesson.hint == nil || lesson.hintDepth == .rule)))
            .accessibilityIdentifier("tutorial-hint")
            ToolButton(title: "Check", symbol: "checkmark.shield", tint: .cyan) { apply(.check) }
                .disabled(lesson.usedCheck || lesson.isComplete || !paintCells.isEmpty)
                .accessibilityIdentifier("tutorial-check")
        }
    }

    private func board(_ lesson: TutorialPractice) -> some View {
        // The transient stroke is rendered immediately, but only its single final action is
        // recorded. This matches normal gameplay Undo and keeps the proof gesture-based.
        let action = CanonicalBoardAction.paint(cells: paintCells, value: paintTarget)
        let preview = paintCells.isEmpty ? lesson.session : ((try? action.replay(on: lesson.session)) ?? lesson.session)
        return PuzzleBoard(session: preview, selected: input.selected,
                    conflicts: preview.conflicts, hintCells: lesson.hintCells,
                    onTap: { cell in
                        let selected = input.selected
                        let action = input.tap(cell, on: lesson.session)
                        if let action { apply(action) }
                        else if selected != input.selected { Haptics.shared.play(.select) }
                    }, onPaint: { cell, first in
                        if first { paintCells = []; paintTarget = nil }
                        guard let current = self.lesson, !current.isComplete,
                              let action = input.paint(cell, isFirst: first, on: current.session),
                              case let .paint(cells, value) = action else { return }
                        if paintCells.isEmpty { paintTarget = value }
                        guard paintTarget == value else { return }
                        for cell in cells where !paintCells.contains(cell) { paintCells.append(cell) }
                    }, onPaintEnd: {
                        let cells = paintCells, value = paintTarget
                        paintCells = []; paintTarget = nil
                        if !cells.isEmpty { apply(.paint(cells: cells, value: value)) }
                    }, mazeGestureVersion: mazeVersion,
                    mazeLocked: lesson.isComplete,
                    onMazeBegin: { let token = UUID(); mazeGesture = token; return token },
                    onMazeCancel: { token in if mazeGesture == token { mazeGesture = nil } },
                    onMaze: { action, _, token in
                        guard mazeGesture == token else { return }
                        mazeGesture = nil
                        apply(action)
                    })
        .allowsHitTesting(!lesson.isComplete)
        // PuzzleBoard owns the per-cell accessibility identifiers; a parent
        // identifier can replace them in the native accessibility tree.
    }

    private func controls(_ lesson: TutorialPractice) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                ToolButton(title: "Undo", symbol: "arrow.uturn.backward", tint: kind.color) {
                    mazeVersion = UUID(); mazeGesture = nil; apply(.undo)
                }.disabled(!lesson.session.canUndo || lesson.isComplete || !paintCells.isEmpty)
                if kind.usesNumberPad {
                    ToolButton(title: "Erase", symbol: "eraser", tint: kind.color) {
                        if let action = input.erase(on: lesson.session) { apply(action) }
                    }
                    ToolButton(title: "Notes", symbol: "pencil.circle", tint: kind.color, isOn: input.noteMode) {
                        input.noteMode.toggle(); Haptics.shared.play(.toggle)
                    }
                }
            }
            if kind.usesNumberPad {
                NumberPad(session: lesson.session, tint: kind.color, noteMode: input.noteMode) { number in
                    if let action = input.enter(number, on: lesson.session) { apply(action) }
                }
            } else if kind == .nonogram {
                Picker("Paint mode", selection: $input.paintMode) {
                    Label("Fill", systemImage: "square.fill").tag(PaintMode.fill)
                    Label("Cross", systemImage: "xmark").tag(PaintMode.cross)
                }.pickerStyle(.segmented)
                .onChange(of: input.paintMode) { _, _ in Haptics.shared.play(.toggle) }
            } else if kind == .mapColouring {
                ColourTray(colours: lesson.session.puzzle.symbols, selected: input.brush) { choose($0) }
            } else if kind == .shapeFit {
                PieceTray(pieces: lesson.session.puzzle.shapePieces, selected: input.brush,
                          placed: lesson.session.completedGroups) { choose($0) }
            }
        }
        .disabled(lesson.isComplete || !paintCells.isEmpty)
    }

    private var completion: some View {
        VStack(spacing: 10) {
            if let result {
                Label(result, systemImage: claimed ? "sparkles" : "checkmark.circle")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(claimed ? .cyan : .white)
                    .multilineTextAlignment(.center)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(result)
                    .accessibilityIdentifier("tutorial-result")
                Button("Done") { dismiss() }.buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("tutorial-done")
            } else {
                if starter && !store.initialTutorialClaimed {
                    Text("Finish to fill your Photon Core once. The Vault is unchanged.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button(pending ? "Saving…" : "Finish tutorial") { finish() }
                    .buttonStyle(.borderedProminent).disabled(pending)
                    .accessibilityIdentifier("tutorial-finish")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func choose(_ brush: Int) {
        guard input.brush != brush else { return }
        input.brush = brush
        Haptics.shared.play(.select)
    }

    private func apply(_ action: CanonicalBoardAction) {
        guard var current = lesson, current.apply(action) else { return }
        lesson = current
        switch action {
        case .check: Haptics.shared.play(current.session.checkFinding == nil ? .checkClean : .conflict)
        case .takeBackMistakes: Haptics.shared.play(.mistakesRemoved)
        default: Haptics.shared.play(action.haptic)
        }
    }

    private func prepare() async {
        guard TutorialAvailability.isEnabled, lesson == nil else { dismiss(); return }
        let generation = store.saveGeneration, playerSeed = store.playerSeed
        let kind = self.kind, starter = self.starter
        let practice = await Task.detached(priority: .userInitiated) {
            starter ? TutorialPractice.initial(playerSeed: playerSeed)
                : TutorialPractice(puzzle: PuzzleGenerator.random(kind: kind, difficulty: .beginner))
        }.value
        guard !Task.isCancelled, generation == store.saveGeneration, playerSeed == store.playerSeed else { return }
        self.generation = generation
        self.seed = playerSeed
        lesson = practice
    }

    private func finish() {
        guard !pending, let lesson, lesson.isComplete, let generation, let seed,
              generation == store.saveGeneration, seed == store.playerSeed else { return }
        guard starter, !store.initialTutorialClaimed else { result = "Practice complete. Your wallet is unchanged."; return }
        guard let proof = lesson.completionProof else { result = "Practice complete. Reopen the first lesson to claim its reward."; return }
        pending = true
        Task { @MainActor in
            defer { pending = false }
            let ok: Bool
            if let authority { ok = await authority.perform(.completeInitialTutorial(proof), in: store) }
            else { ok = store.claimInitialTutorial(proof, generation: generation) }
            guard generation == store.saveGeneration, seed == store.playerSeed else { return }
            if ok && store.initialTutorialClaimed {
                claimed = true
                result = "Photon Core full!"
                Haptics.shared.play(.reward)
            } else if store.initialTutorialClaimed {
                result = "Practice complete. The starter reward was already claimed."
            } else {
                result = "Practice complete. The Core refill could not be saved; try the first lesson again."
            }
        }
    }
}

/// Game-native entry point shared by Today, the tutorial catalog and contextual How to play.
struct TutorialLessonLink<Label: View>: View {
    let kind: PuzzleKind
    var starter = false
    @ViewBuilder let label: () -> Label
    @State private var show = false

    var body: some View {
        Button { show = true } label: { label() }
            .buttonStyle(PressableStyle())
            .fullScreenCover(isPresented: $show) { TutorialLessonView(kind: kind, starter: starter) }
    }
}

struct TutorialCatalogView: View {
    @Environment(ProgressStore.self) private var store
    @Environment(\.adaptiveNavigation) private var navigation
    var body: some View {
        // One lesson per line on a phone; several across where there is room.
        let columns = navigation.hasColumns ? [GridItem(.adaptive(minimum: 260), spacing: 12)]
            : [GridItem(.flexible())]
        return TabScreen(width: .pushed) {
            TabHeader(title: "Tutorials") { EmptyView() }
            TutorialLessonLink(kind: .latinSquare, starter: true) {
                HStack {
                    Label("First steps", systemImage: "sparkles").font(.headline)
                    Spacer()
                    Text(store.initialTutorialClaimed ? "Replay" : "Fill your Core").font(.caption)
                    Image(systemName: "chevron.right")
                }.padding(14).cosmicCard(.cyan, radius: 14)
            }.accessibilityIdentifier("tutorial-starter")
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(store.allowsInternalPuzzlePreview ? PuzzleKind.internalSoloKindsV1 : PuzzleKind.releasedKindsV1) { kind in
                    TutorialLessonLink(kind: kind) {
                        HStack(spacing: 12) {
                            PlanetBadge(kind: kind, size: 36)
                            Text(kind.displayName).font(.subheadline.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption)
                        }.padding(10).cosmicCard(kind.color, radius: 14)
                    }.accessibilityIdentifier("tutorial-kind-\(kind.id)")
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}
