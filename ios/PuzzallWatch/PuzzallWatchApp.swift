import SwiftUI
import PuzzallKit

@main
struct PuzzallWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            if WatchPracticeAccess.isAllowed {
                WatchLocalPracticeRoot()
            } else if WatchPracticeAccess.onlineEnabled && !WatchPracticeAccess.isForcedLocked {
                CanonicalTinyPuzzleView()
            } else {
                WatchOnlineUnavailableView()
            }
        }
    }
}

/// Both local practice formats use the same Watch board, gestures and
/// GameSession. Keep their save namespaces independent.
private struct WatchLocalPracticeRoot: View {
    @AppStorage("watch-qualified-mode") private var qualified = true
    var body: some View {
        TinyPuzzleView(qualified:qualified, switchMode:{ qualified.toggle() })
            .id(qualified)
    }
}

/// Legacy Watch practice is independent and never mounted when canonical
/// online mode is active. The online route uses a separate phone relay.
private enum WatchPracticeAccess {
    static var internalPreview:Bool {
        #if PUZZALL_DEV_MODE
        true
        #else
        false
        #endif
    }
    static var onlineEnabled: Bool {
        #if PUZZALL_DEV_MODE
        CanonicalOnlineRollout.isEnabled
        #else
        false
        #endif
    }
    static var isForcedLocked: Bool {
        #if DEBUG
        // Test may only tighten the gate, never bypass an enabled online rollout.
        ProcessInfo.processInfo.arguments.contains("-canonical-watch-lock")
        #else
        false
        #endif
    }
    static var isAllowed: Bool {
        CanonicalOnlineRollout.allowsLocalWatchPractice(
            onlineEnabled: onlineEnabled, forceLock: isForcedLocked)
    }
}

private struct WatchOnlineUnavailableView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "iphone.and.arrow.forward")
                .font(.title2)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("Continue on iPhone")
                .font(.headline)
                .accessibilityIdentifier("tiny-online-locked")
            Text("Online Watch play isn't available yet. Your puzzles are saved here.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 8)
        // Read-only status. No login, purchase, haptic, or hidden offline action.
    }
}

/// Same large board and gesture-first tools, exclusively from the acknowledged
/// paired-phone presentation. No optimistic edits or local save.
private struct CanonicalTinyPuzzleView: View {
    @State private var client = CanonicalWatchClient()
    @State private var onBoard = false
    @State private var showRules = false
    @State private var pendingType: TinyPuzzle?
    @State private var selectedCell: Int?
    @State private var haptics = WatchHaptics()
    @AppStorage("tiny-haptics") private var hapticsEnabled = true // presentation preference only
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var crownFocused: Bool

    var body: some View {
        NavigationStack {
            Group {
                if let board = client.practice?.board, showRules {
                    TinyRulesView(type: board.type)
                } else if let board = client.practice?.board, onBoard {
                    boardScreen(board)
                } else if client.practice != nil {
                    menu
                } else {
                    VStack(spacing: 8) {
                        if client.busy {
                            Image("BrandMark").resizable().scaledToFit()
                                .frame(width: 48, height: 48)
                                .accessibilityHidden(true)
                        }
                        Text(client.connectionMessage).font(.caption).multilineTextAlignment(.center)
                        if client.busy { ProgressView() }
                        else {
                            Button("Reconnect") { client.reconnect() }
                                .accessibilityIdentifier("tiny-online-reconnect")
                        }
                    }
                    .padding(.horizontal, 8)
                    .accessibilityIdentifier("tiny-online-connection")
                }
            }
            .toolbar {
                if showRules {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showRules = false; onBoard = false } label: { Image(systemName: "xmark") }
                            .accessibilityLabel("OK")
                    }
                } else if onBoard, let board = client.practice?.board {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { leaveBoard(board) } label: { Image(systemName: "chevron.backward") }
                            .accessibilityLabel("Puzzle menu").disabled(client.busy)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        if board.completed {
                            Button { begin(board.type, replace: false) } label: { Image(systemName: "chevron.forward") }
                                .accessibilityLabel("Next").disabled(!client.canAct)
                        } else {
                            Button { act(.undo) } label: {
                                HStack(spacing: 2) {
                                    Image(systemName: "arrow.uturn.backward")
                                    if board.nextUndoPenalty > 0 { Text("+\(board.nextUndoPenalty)s").font(.caption2.monospacedDigit()) }
                                }
                            }
                            .accessibilityIdentifier("tiny-undo")
                            .accessibilityLabel(board.nextUndoPenalty > 0 ? "Undo, adds \(board.nextUndoPenalty) seconds" : "Undo")
                            .disabled(!client.canAct || !board.canUndo)
                        }
                    }
                }
            }
        }
        .task { client.activate() }
        .onDisappear { client.suspend() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { client.activate() }
            else { client.suspend(); onBoard = false; showRules = false; pendingType = nil }
        }
        .onChange(of: client.practice == nil) { _, absent in
            if absent { onBoard = false; showRules = false; selectedCell = nil; pendingType = nil }
        }
        .task(id: onBoard && scenePhase == .active && !showRules) {
            guard onBoard, scenePhase == .active, !showRules else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                guard !Task.isCancelled, onBoard, !showRules else { return }
                if client.canAct, let board = client.practice?.board, board.clockStarted, !board.completed {
                    client.perform(.checkpoint)
                }
            }
        }
        .confirmationDialog("Replace unfinished puzzle?", isPresented: Binding(
            get: { pendingType != nil }, set: { if !$0 { pendingType = nil } }), titleVisibility: .visible) {
                Button("Start new", role: .destructive) {
                    if let type = pendingType { begin(type, replace: true) }
                    pendingType = nil
                }
                Button("Cancel", role: .cancel) { pendingType = nil }
            }
    }

    private var menu: some View {
        ScrollView {
            VStack(spacing: 4) {
                if client.practice?.board?.completed == false {
                    Button("Resume") {
                        client.perform(.resume) { if $0 { selectedCell = nil; onBoard = true } }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!client.canAct)
                }
                TinyPuzzlePicker(types: TinyPuzzle.canonicalCases, solved: client.practice?.solved ?? [:]) { type in
                    if client.practice?.board?.completed == false { pendingType = type }
                    else { begin(type, replace: false) }
                }
                .disabled(!client.canAct)
                Button { hapticsEnabled.toggle() } label: {
                    Label(hapticsEnabled ? "Haptics on" : "Haptics off", systemImage: hapticsEnabled ? "waveform" : "waveform.slash")
                        .font(.caption2)
                }.buttonStyle(.plain)
            }
        }
        .navigationTitle("Puzzall")
    }

    private func boardScreen(_ board: CanonicalTinyPresentation.Board) -> some View {
        GeometryReader { proxy in
            let footer: CGFloat = 20
            let height = max(0, proxy.size.height - footer - 2)
            let width = max(0, min(proxy.size.width - 4, height * 1.35))
            VStack(spacing: 2) {
                TinyBoard(display: .init(board), width: width, height: height, selectedCell: selectedCell, tap: { cell in
                    guard client.canAct else { return }
                    selectedCell = cell
                    crownFocused = true
                    act(.tap(cell))
                })
                .disabled(!client.canAct)
                HStack(spacing: 3) {
                    Button {
                        if board.completed { showRules = true }
                        else { client.perform(.pause) { if $0 { showRules = true } } }
                    } label: { Image(systemName: board.type.kind.symbol).foregroundStyle(board.type.kind.color) }
                    .buttonStyle(.plain).disabled(client.busy)
                    .accessibilityLabel("Puzzle rules")
                    Spacer(minLength: 1)
                    if client.busy { ProgressView().controlSize(.mini) }
                    else if board.completed { Text("Solved!").foregroundStyle(.green) }
                    else {
                        let seconds = Int(min(max(0, board.elapsed), 2_000_000_000))
                        Text("\(seconds / 60):\(String(format: "%02d", seconds % 60))")
                            .accessibilityIdentifier("tiny-time")
                    }
                }.font(.caption2.monospacedDigit()).frame(width: width, height: footer)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .focusable().focused($crownFocused)
            .digitalCrownRotation(Binding(get: {
                guard let cell = selectedCell, board.entries.indices.contains(cell) else { return 0 }
                return Double(board.type.symbols.firstIndex(of: board.entries[cell]) ?? 0)
            }, set: { value in
                guard client.canAct, value.isFinite, let cell = selectedCell, board.entries.indices.contains(cell),
                      !board.given.contains(cell) else { return }
                let index = Int(value.rounded())
                guard board.type.symbols.indices.contains(index), board.entries[cell] != board.type.symbols[index] else { return }
                act(.set(cell, board.type.symbols[index]))
            }), from: 0, through: Double(board.type.symbols.count - 1), by: 1, sensitivity: .medium,
               isContinuous: true, isHapticFeedbackEnabled: false)
            .onAppear { crownFocused = true }
            .highPriorityGesture(DragGesture(minimumDistance: 20).onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                if value.translation.width > 20 { leaveBoard(board) }
                else if value.translation.width < -20, board.canUndo { act(.undo) }
            })
        }.padding(.horizontal, 2)
    }

    private func begin(_ type: TinyPuzzle, replace: Bool) {
        client.perform(.begin(type, replace: replace)) { accepted in
            guard accepted else { return }
            selectedCell = nil
            onBoard = true
            if hapticsEnabled { haptics.play(replace ? .destructive : .confirm) }
        }
    }

    private func leaveBoard(_ board: CanonicalTinyPresentation.Board) {
        if board.completed { onBoard = false; selectedCell = nil }
        else if client.canAct {
            client.perform(.pause) { if $0 { onBoard = false; selectedCell = nil } }
        }
    }

    private func act(_ action: CanonicalWatchOperation.Action) {
        let before = client.practice?.board?.completed
        client.perform(action) { accepted in
            guard accepted, hapticsEnabled else { return }
            if before == false, client.practice?.board?.completed == true { haptics.play(.solved) }
            else if case .undo = action { haptics.play(.undo) }
            else { haptics.play(.place) }
        }
    }
}

private struct TinyPuzzlePicker: View {
    let types: [TinyPuzzle]
    let solved: [TinyPuzzle: Int]
    let select: (TinyPuzzle) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 5)], spacing: 5) {
            ForEach(types) { type in
                Button { select(type) } label: {
                    PuzzleProgressGlyph(family: type.kind, size: 36)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(type.title)
                .accessibilityValue("\(solved[type] ?? 0) solved")
                .accessibilityIdentifier("tiny-picker-\(type.rawValue)")
            }
        }
        .padding(.horizontal, 2)
    }
}

private struct TinySave: Codable, Sendable {
    let type: TinyPuzzle
    let session: GameSession
}

private struct TinyPuzzleView: View {
    let qualified: Bool
    let switchMode: () -> Void
    #if PUZZALL_DEV_MODE
    @AppStorage("watch-qualified-internal-practice-v1") private var qualifiedSave=Data()
    @AppStorage("watch-qualified-internal-solved-v1") private var qualifiedSolved=Data()
    @AppStorage("watch-qualified-practice-v1") private var priorQualifiedSave=Data()
    @AppStorage("watch-qualified-solved-v1") private var priorQualifiedSolved=Data()
    #else
    @AppStorage("watch-qualified-practice-v1") private var qualifiedSave=Data()
    @AppStorage("watch-qualified-solved-v1") private var qualifiedSolved=Data()
    #endif
    private var qualifiedLoadBytes:Data {
        #if PUZZALL_DEV_MODE
        qualifiedSave.isEmpty ? priorQualifiedSave:qualifiedSave
        #else
        qualifiedSave
        #endif
    }
    private var qualifiedCountBytes:Data {
        #if PUZZALL_DEV_MODE
        qualifiedSolved.isEmpty ? priorQualifiedSolved:qualifiedSolved
        #else
        qualifiedSolved
        #endif
    }
    @State private var band: Difficulty = .beginner
    @State private var choosingBand: TinyPuzzle?
    @State private var pendingBand: Difficulty?
    @State private var generationID: UUID?
    @State private var generationError: String?
    @State private var restoreFailed = false
    @State private var mazePan = false
    // Watch-only legacy practice data. No app group, import, account identity or shared ledger.
    @AppStorage("tiny-puzzle-v1") private var saved = Data()
    @AppStorage("tiny-haptics") private var hapticsEnabled = true
    /// Boards solved per type, kept on the Watch only (raw value -> count).
    @AppStorage("tiny-solved-v1") private var solvedData = Data()
    @State private var type: TinyPuzzle = .latin
    @State private var game: GameSession?
    @State private var onBoard = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var clockArmed = false
    private var watchClockRunning: Bool {
        guard scenePhase == .active, onBoard, !showRules, clockArmed,
              let game, !game.completed else { return false }
        return ClockStart.isRunning(game)
    }
    @State private var loaded = false
    @State private var pendingType: TinyPuzzle?
    @State private var showRules = false
    @State private var haptics = WatchHaptics()
    /// What the last change meant for the rules, waiting to be felt (see `commitCell`).
    @State private var verdict: Task<Void, Never>?
    /// The cell being stepped through its values, and the lines complete before the first step.
    @State private var stepping: (cell: Int, groups: Set<Int>)?
    @State private var selectedCell: Int?
    // Retain the actual Crown position even between whole-symbol detents.
    // Deriving the binding from entries discards substeps on unchanged values.
    @State private var crownPosition = 0.0
    @FocusState private var crownFocused: Bool

    var body: some View {
        // The board, rules and menu share one navigation bar, so the buttons sit in the row beside
        // the clock instead of an extra header line under it.
        NavigationStack {
            Group {
                if !loaded {
                    VStack(spacing: 4) {
                        Image("BrandMark").resizable().scaledToFit()
                            .frame(width: 80, height: 80)
                            .accessibilityHidden(true)
                        Text("Opening saved game…").font(.caption2)
                    }
                } else if showRules {
                    if qualified, let game {
                        ScrollView {
                            VStack(alignment:.leading,spacing:6) {
                                Text(game.puzzle.kind.displayName).font(.headline)
                                Text(game.puzzle.difficulty.displayName).font(.caption2)
                                if let total=game.puzzle.magicConstant { Text("Each line totals \(total)").font(.caption.weight(.semibold)) }
                                ForEach(game.puzzle.kind.rules,id:\.self) { Text($0).font(.caption2).fixedSize(horizontal:false,vertical:true) }
                                if type == .maze { Text("Tap the hand to pan the full maze; tap the pencil to draw or remove a path.").font(.caption2) }
                            }
                        }
                    } else { TinyRulesView(type: type) }
                } else if let choosingBand {
                    difficultyMenu(choosingBand)
                } else if onBoard, let game {
                    boardScreen(game)
                } else {
                    menuScreen
                }
            }
            .toolbar { toolbarItems }
        }
        .task(id:loaded) {
            guard WatchPracticeAccess.isAllowed, !loaded else { return }
            if qualified, !qualifiedLoadBytes.isEmpty {
                let bytes=qualifiedLoadBytes
                let state = await Task.detached(priority:.userInitiated) {
                    guard let decoded=try? JSONDecoder().decode(TinySave.self,from:bytes),
                          WatchQualifiedPractice.valid(decoded.session,type:decoded.type,internalPreview:WatchPracticeAccess.internalPreview) else { return Optional<TinySave>.none }
                    return decoded
                }.value
                guard !Task.isCancelled, WatchPracticeAccess.isAllowed else { return }
                if let state { type=state.type; game=state.session; band=state.session.puzzle.difficulty }
                else { restoreFailed=true }
            } else if !qualified,
                      let state = try? JSONDecoder().decode(TinySave.self, from: saved),
                      TinyPuzzle.legacyCases.contains(state.type),
                      state.session.puzzle.kind == state.type.kind,
                      state.session.puzzle.size == state.type.size,
                      state.session.entries.count == state.session.puzzle.cellCount,
                      state.session.hasValidMazeState,
                      PuzzleValidator.validate(state.session.puzzle).isValid,
                      (state.type != .shape || TinyShapeFit.validBoard(state.session)) {
                type = state.type
                game = state.session
            }
            loaded = true
        }
        .onDisappear { generationID=nil }
        .task(id: watchClockRunning) {
            guard WatchPracticeAccess.isAllowed, watchClockRunning else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                guard !Task.isCancelled, WatchPracticeAccess.isAllowed, watchClockRunning, var current = game else { return }
                current.elapsed += 1
                game = current
                persist()
                play(.clockTick)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { interruptClock() }
        }
        .onChange(of: showRules) { _, presented in
            if presented { interruptClock() }
        }
        .confirmationDialog("Replace unfinished puzzle?", isPresented: Binding(
            get: { pendingType != nil },
            set: { if !$0 { pendingType = nil; pendingBand=nil } }
        ), titleVisibility: .visible) {
            Button("Start new", role: .destructive) {
                if let next = pendingType { start(next, replacing: true, requestedBand:pendingBand) }
                pendingType = nil
            }
            Button("Cancel", role: .cancel) { pendingType = nil }
        }
    }

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        if showRules {
            ToolbarItem(placement: .topBarLeading) {
                Button { showRules = false } label: { Image(systemName: "xmark") }
                    .accessibilityLabel("OK")
            }
        } else if onBoard, let game {
            ToolbarItem(placement: .topBarLeading) {
                Button { onBoard = false } label: { Image(systemName: "chevron.backward") }
                    .accessibilityLabel("Puzzle menu")
            }
            ToolbarItem(placement: .topBarTrailing) {
                if game.completed {
                    Button { start(type) } label: { Image(systemName: "chevron.forward") }
                        .accessibilityLabel("Next")
                } else {
                    Button(action: undo) {
                        HStack(spacing: 2) {
                            Image(systemName: "arrow.uturn.backward")
                            if game.nextUndoPenaltySeconds > 0 {
                                Text("+\(game.nextUndoPenaltySeconds)s").font(.caption2.monospacedDigit())
                            }
                        }
                    }
                    .accessibilityLabel(game.nextUndoPenaltySeconds > 0
                        ? "Undo, adds \(game.nextUndoPenaltySeconds) \(game.nextUndoPenaltySeconds == 1 ? "second" : "seconds")" : "Undo")
                    .accessibilityIdentifier("tiny-undo")
                    .disabled(!game.canUndo)
                }
            }
        }
    }

    private func boardScreen(_ game: GameSession) -> some View {
        GeometryReader { proxy in
            let footer: CGFloat = 20
            let boardHeight = max(0, proxy.size.height - footer - 2)
            let boardWidth = max(0, min(proxy.size.width - 4, boardHeight * 1.35))
            VStack(spacing: 2) {
                if qualified {
                    qualifiedGrid(game,width:boardWidth,height:boardHeight)
                } else if type == .maze {
                    TinyMazeBoard(session: game, side: min(boardWidth, boardHeight)) { action, duration in
                        editMaze(action, duration: duration, expected: game)
                    }
                    .frame(width: boardWidth, height: boardHeight)
                } else if type == .shape {
                    TinyShapeBoard(session: game, size: CGSize(width: boardWidth, height: boardHeight),
                                   place: { piece, shape, anchor in
                        editShape(piece: piece, shape: shape, anchor: anchor, expected: game)
                    }, remove: { piece in
                        editShape(piece: piece, shape: [], anchor: nil, expected: game)
                    }, select: { play(.select) })
                } else if type == .knight {
                    TinyBoard(game: game, width: boardWidth, height: boardHeight, selectedCell: selectedCell, tap: tap)
                } else if type.kind.isMoveBased {
                    TinyMoveBoard(game: game, size: CGSize(width: boardWidth, height: boardHeight),
                                  selection: selectedCell, tap: tapMoveTarget)
                } else {
                    TinyBoard(game: game, width: boardWidth, height: boardHeight, selectedCell: selectedCell, tap: tap)
                        .focusable()
                        .focused($crownFocused)
                        .digitalCrownRotation(crownValue, from: 0, through: Double(symbols.count - 1),
                                              by: 1, sensitivity: .medium, isContinuous: true,
                                              isHapticFeedbackEnabled: hapticsEnabled)
                }
                HStack(spacing: 3) {
                    Button { showRules = true } label: {
                        HStack(spacing: 2) {
                            Image(systemName: type.kind.symbol)
                                .foregroundStyle(type.kind.color)
                            Image(systemName: "info.circle").font(.caption2)
                        }
                        .frame(minHeight: footer)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Puzzle rules")
                    if qualified && type == .maze {
                        Button { mazePan.toggle();play(.toggle) } label: {
                            Image(systemName:mazePan ? "hand.raised.fill" : "pencil.tip")
                                .frame(minWidth:28,minHeight:footer)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(mazePan ? "Switch to drawing" : "Pan board")
                        .accessibilityHint(mazePan ? "Swipe to move the viewport" : "Toggle pan mode to move around the larger maze")
                    }
                    Spacer(minLength: 1)
                    Text(game.completed ? "Solved!" : progressText(game))
                        .lineLimit(1).minimumScaleFactor(0.65)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(game.completed ? Color.green : Color.secondary)
                        .accessibilityIdentifier("tiny-progress")
                    if game.effectiveElapsed > 0 || (!game.completed && ClockStart.isRunning(game)) {
                        Text(timeText(game.effectiveElapsed)).font(.caption2.monospacedDigit())
                            .lineLimit(1).minimumScaleFactor(0.65)
                            .accessibilityLabel("Time \(timeText(game.effectiveElapsed))")
                            .accessibilityIdentifier("tiny-time")
                    }
                }
                .frame(width: boardWidth, height: footer)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
            .onAppear {
                if crownEditable { synchronizeCrown(); focusCrown() }
            }
            // Opening the menu or the rules leaves the board: its verdict goes with it.
            .onDisappear {
                crownFocused = false
                verdict?.cancel(); verdict = nil; stepping = nil
            }
            // Maze owns horizontal drags; its explicit toolbar buttons remain available.
            .highPriorityGesture(DragGesture(minimumDistance: 20).onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > abs(dy) * 1.5 else { return }
                if dx > 20 { onBoard = false }
                else if dx < -20, !game.completed { undo() }
            }, including: qualified ? .none : type == .maze ? .subviews : .all)
        }
        .padding(.horizontal, 2)
    }

    private var crownEditable:Bool {
        !type.kind.isMoveBased && type != .maze && type != .shape && (qualified || type != .knight)
    }

    @ViewBuilder
    private func qualifiedGrid(_ game:GameSession,width:CGFloat,height:CGFloat) -> some View {
        let n=CGFloat(game.puzzle.size)
        if type == .maze {
            let side=max(max(width,height),n*44)
            ScrollView([.horizontal,.vertical]) {
                TinyMazeBoard(session:game,side:side,drawingEnabled:!mazePan) { action,duration in
                    editMaze(action,duration:duration,expected:game)
                }
            }
            .scrollDisabled(!mazePan)
            .frame(width:width,height:height)
        } else if type == .shape {
            let side=max(height,n*45)
            ScrollView([.horizontal,.vertical]) {
                TinyShapeBoard(session:game,size:CGSize(width:side+104,height:side),
                    place:{ piece,shape,anchor in editShape(piece:piece,shape:shape,anchor:anchor,expected:game) },
                    remove:{ piece in editShape(piece:piece,shape:[],anchor:nil,expected:game) },
                    select:{ play(.select) })
            }
            .frame(width:width,height:height)
        } else if type.kind.isMoveBased {
            let columns:CGFloat=(type == .hanoi || type == .jugs) ? 3 : n
            let rows:CGFloat=(type == .hanoi || type == .jugs) ? 3 : type == .storehouse ? 2 : n
            ScrollView([.horizontal,.vertical]) {
                TinyMoveBoard(game:game,size:CGSize(width:max(width,columns*48),height:max(height,rows*48)),
                    selection:selectedCell,tap:tapMoveTarget)
            }
            .frame(width:width,height:height)
        } else {
            let nonogram=game.puzzle.kind == .nonogram
            let runRows=game.puzzle.rowClues.map(\.count).max() ?? 0
            let runColumns=game.puzzle.columnClues.map(\.count).max() ?? 0
            let w=max(width,n*54+(nonogram ? CGFloat(max(27,runRows*16)):28))
            let h=max(height,n*54+(nonogram ? CGFloat(max(24,runColumns*13)):28))
            ScrollView([.horizontal,.vertical]) {
                TinyBoard(game:game,width:w,height:h,selectedCell:selectedCell,tap:tap)
                    .focusable()
                    .focused($crownFocused)
                    .digitalCrownRotation(crownValue,from:0,through:Double(symbols.count-1),by:1,
                        sensitivity:.medium,isContinuous:true,isHapticFeedbackEnabled:hapticsEnabled)
            }
            .frame(width:width,height:height)
            .accessibilityHint("Swipe to reveal the rest of the full board. Select a square, then turn the Digital Crown to enter a symbol.")
        }
    }

    private func difficultyMenu(_ type:TinyPuzzle) -> some View {
        ScrollView {
            VStack(spacing:6) {
                PuzzleProgressGlyph(family:type.kind,size:36)
                ForEach(WatchQualifiedPractice.levels(for:type,internalPreview:WatchPracticeAccess.internalPreview)) { level in
                    Button(level.displayName) {
                        choosingBand=nil
                        if let game,!game.completed { pendingType=type;pendingBand=level }
                        else { start(type,requestedBand:level) }
                    }
                }
                Button("Cancel",role:.cancel) { choosingBand=nil }
            }
        }
        .navigationTitle("Difficulty")
    }

    private var menuScreen: some View {
        ScrollView {
            VStack(spacing: 4) {
                if let game, !game.completed {
                    Button {
                    guard WatchPracticeAccess.isAllowed else { return }
                    onBoard = true
                    clockArmed = true
                } label: {
                        Text("Resume").font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 32)
                            .background(Color.accentColor.opacity(0.45), in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                if generationID != nil {
                    ProgressView("Preparing puzzle…").font(.caption2)
                    Button("Cancel") { generationID=nil }
                } else if restoreFailed {
                    Text("Saved full puzzle could not be opened. It has not been replaced.").font(.caption2)
                    Button("Reload") { restoreFailed=false;loaded=false }
                } else {
                    if let generationError { Text(generationError).font(.caption2) }
                    let options=qualified ? WatchQualifiedPractice.families(internalPreview:WatchPracticeAccess.internalPreview) : TinyPuzzle.legacyCases
                    TinyPuzzlePicker(types:options,
                        solved:Dictionary(uniqueKeysWithValues:options.map{($0,solvedCounts[$0.rawValue] ?? 0)})) { option in
                        if qualified { choosingBand=option }
                        else if let game,!game.completed { pendingType=option }
                        else { start(option) }
                    }
                }
                Button(qualified ? "Mini puzzles" : "Full puzzles") { switchMode() }
                Button {
                    guard WatchPracticeAccess.isAllowed else { return }
                    hapticsEnabled.toggle()
                    if hapticsEnabled { play(.toggle) }
                } label: {
                    Label(hapticsEnabled ? "Haptics on" : "Haptics off",
                          systemImage: hapticsEnabled ? "waveform" : "waveform.slash")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(hapticsEnabled ? "Turn haptics off" : "Turn haptics on")
                WatchFriendHintsSection()
                WatchGlanceSection()
            }
            .padding(.horizontal, 2)
        }
        .navigationTitle("Puzzall")
    }

    private func progressText(_ session: GameSession) -> String {
        if qualified && !type.kind.isMoveBased && type != .maze && type != .shape {
            if let total=session.puzzle.magicConstant { return "Σ\(total)" }
            if type == .queens { return "\(session.entries.filter{$0==1}.count)/\(session.puzzle.size)" }
            if type == .map { let p=type.progress(session);return "\(p.done)/\(p.total)" }
            return "\(session.entries.compactMap{$0}.count)/\(session.puzzle.cellCount)"
        }
        if type == .maze { return "\(session.mazeEdges.count) edges" }
        if type == .knight, let next = TinyKnightTour.nextNumber(size: session.puzzle.size, entries: session.entries) {
            return "Next: \(next)"
        }
        if type.kind.isMoveBased {
            if session.isStuck { return "Undo" }
            if let left = session.movesLeft { return "\(left) left" }
            return "\(session.entries.filter { $0 == 1 }.count) pegs"
        }
        let progress = type.progress(session)
        return type == .queens ? "\(progress.done)/\(progress.total) queens" : "\(progress.done)/\(progress.total)"
    }

    /// Once play has begun, an interruption must hide the board. The existing
    /// Resume row restores it and starts the clock together, without a fresh attempt.
    private func interruptClock() {
        clockArmed = false
        if let game, !game.completed, ClockStart.isRunning(game) { onBoard = false }
        persist()
    }

    private func timeText(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.isFinite ? min(max(0, seconds), 2_000_000_000_000) : 0)
        return "\(total / 60):\(String(format: "%02d", total % 60))"
    }

    private var solvedCounts: [String: Int] {
        (try? JSONDecoder().decode([String: Int].self, from: qualified ? qualifiedCountBytes : solvedData)) ?? [:]
    }

    private func recordSolve(_ solvedType: TinyPuzzle) {
        guard WatchPracticeAccess.isAllowed else { return }
        var counts = solvedCounts
        counts[solvedType.rawValue, default: 0] += 1
        if let data = try? JSONEncoder().encode(counts) { if qualified { qualifiedSolved=data } else { solvedData=data } }
    }

    private func start(_ next:TinyPuzzle,replacing:Bool=false,requestedBand:Difficulty?=nil) {
        guard WatchPracticeAccess.isAllowed, generationID==nil, !restoreFailed, (qualified ? WatchQualifiedPractice.families(internalPreview:WatchPracticeAccess.internalPreview):TinyPuzzle.legacyCases).contains(next) else { return }
        if qualified {
            let level=requestedBand ?? band
            let id=UUID(), seed=UInt64.random(in:1...UInt64.max)
            generationID=id;generationError=nil
            Task { @MainActor in
                let candidate=await Task.detached(priority:.userInitiated) {
                    WatchQualifiedPractice.generate(next,band:level,seed:seed,internalPreview:WatchPracticeAccess.internalPreview)
                }.value
                guard WatchPracticeAccess.isAllowed,generationID==id else { return }
                generationID=nil
                guard let candidate else { generationError="Couldn't prepare this level. Your previous puzzle is unchanged.";return }
                band=level
                begin(next,candidate,replacing:replacing)
            }
        } else { begin(next,GameSession(puzzle:next.generate(seed:UInt64.random(in:1...UInt64.max))),replacing:replacing) }
    }

    private func begin(_ next:TinyPuzzle,_ candidate:GameSession,replacing:Bool) {
        verdict?.cancel();stepping=nil;type=next;selectedCell=nil;crownPosition=0;mazePan=false
        game=candidate;persist();onBoard=true;clockArmed=false
        play(replacing ? .destructive : .confirm)
    }

    private var symbols: [Int?] {
        if qualified, let game { return WatchQualifiedPractice.symbols(for:game) }
        return type.symbols
    }

    private var crownValue: Binding<Double> {
        Binding { crownPosition } set: { value in
            guard WatchPracticeAccess.isAllowed, onBoard, !showRules, scenePhase == .active,
                  value.isFinite, value >= 0, value <= Double(symbols.count - 1),
                  let cell = selectedCell, var current = game, !current.completed,
                  current.entries.indices.contains(cell), !current.isGiven(cell) else { return }
            crownPosition = value
            let index = Int(value.rounded())
            guard symbols.indices.contains(index), current.entries[cell] != symbols[index] else { return }
            let previousGroups = current.completedGroups
            guard qualified ? WatchQualifiedPractice.set(symbols[index],at:cell,type:type,session:&current,internalPreview:WatchPracticeAccess.internalPreview) : type.setSymbol(symbols[index], at: cell, session: &current) else { return }
            commitCell(current, cell: cell, previousGroups: previousGroups, byCrown: true)
        }
    }

    /// A tap, undo or board return sets the Crown's origin to the actual entry.
    /// Ordinary Crown substeps deliberately do not round-trip through GameSession.
    private func synchronizeCrown() {
        guard let current = game, let cell = selectedCell, current.entries.indices.contains(cell) else {
            crownPosition = 0
            return
        }
        crownPosition = Double(symbols.firstIndex(of: current.entries[cell]) ?? 0)
    }

    private func focusCrown() {
        crownFocused = true
        // Toolbar and cell buttons finish their native focus transfer after their
        // action. Reassert the board on the next main-actor turn, but never after
        // an interruption, selection change or puzzle replacement.
        let cell = selectedCell
        let puzzle = game?.puzzle
        Task { @MainActor in
            guard WatchPracticeAccess.isAllowed, onBoard, !showRules, scenePhase == .active,
                  game?.puzzle == puzzle, selectedCell == cell else { return }
            crownFocused = true
        }
    }

    private func tap(_ cell: Int) {
        guard WatchPracticeAccess.isAllowed, var current = game else { return }
        let previousGroups = current.completedGroups
        guard qualified ? WatchQualifiedPractice.tap(cell,type:type,session:&current,internalPreview:WatchPracticeAccess.internalPreview) : type.tap(cell, session: &current) else { return }
        selectedCell = cell
        commitCell(current, cell: cell, previousGroups: previousGroups)
        if qualified || type != .knight { synchronizeCrown(); focusCrown() }
    }

    private func editShape(piece: Int, shape: [GridPoint], anchor: Int?, expected: GameSession) {
        guard WatchPracticeAccess.isAllowed, type == .shape, onBoard, !showRules,
              scenePhase == .active, var current = game, current.puzzle == expected.puzzle,
              current.history == expected.history, !current.completed else { return }
        let changed: Bool
        if let anchor { changed = TinyShapeFit.place(piece: piece, shape: shape, anchor: anchor, session: &current) }
        else { changed = TinyShapeFit.remove(piece: piece, session: &current) }
        guard changed else { return }
        verdict?.cancel(); stepping = nil; selectedCell = nil
        clockArmed = !current.completed
        game = current
        persist()
        if current.completed { recordSolve(type); play(.solved) }
        else { play(anchor == nil ? .clear : .move) }
    }

    private func editMaze(_ action: CanonicalBoardAction, duration: TimeInterval, expected: GameSession) {
        guard WatchPracticeAccess.isAllowed, type == .maze, onBoard, !showRules,
              scenePhase == .active, var current = game, current.puzzle == expected.puzzle,
              current.history == expected.history, !current.completed else { return }
        let firstMove = !ClockStart.isRunning(current)
        let removing: Bool
        let changed: Bool
        switch action {
        case .mazeDraw(let cells): changed = current.drawMaze(cells); removing = false
        case .mazeRemove(let edge): changed = current.removeMaze(edge); removing = true
        default: return
        }
        guard changed else { return }
        if firstMove, !removing, duration.isFinite { current.elapsed += max(0, duration) }
        verdict?.cancel(); stepping = nil; selectedCell = nil
        clockArmed = !current.completed
        game = current
        persist()
        if current.completed { recordSolve(type); play(.solved) }
        else { play(removing ? .clear : .move) }
    }

    private func tapMoveTarget(_ target: Int) {
        guard WatchPracticeAccess.isAllowed, type.kind.isMoveBased,
              var current = game, !current.completed else { return }
        let legal = current.legalMoves
        let action: PuzzleMove?
        switch type {
        case .sowing, .storehouse, .sliding:
            action = legal.first { $0.from == target }
        default:
            if let source = selectedCell, let move = legal.first(where: { $0.from == source && $0.to == target }) {
                action = move
            } else {
                if legal.contains(where: { $0.from == target }), selectedCell != target {
                    selectedCell = target
                    play(.select)
                } else if selectedCell == target { selectedCell = nil }
                return
            }
        }
        guard let action, current.make(action) else { return }
        verdict?.cancel()
        stepping = nil
        selectedCell = nil
        clockArmed = !current.completed
        game = current
        persist()
        if current.completed { recordSolve(type); play(.solved) }
        else if current.isStuck { play(.stuck) }
        else { play(.move) }
    }

    /// Taps and the crown both step a cell through its values, so most values are only on the way
    /// to the one the player wants. The touch is felt at once (the crown has its own detents); a
    /// broken rule or a finished line is felt once the player stops there.
    private func commitCell(_ current: GameSession, cell: Int, previousGroups: Set<Int>, byCrown: Bool = false) {
        guard WatchPracticeAccess.isAllowed else { return }
        verdict?.cancel()
        let justSolved = current.completed && game?.completed == false
        clockArmed = !current.completed
        game = current
        persist()
        if justSolved { recordSolve(type) }
        if current.completed {
            play(.solved)
            return
        }
        if !byCrown {
            // A queens cross is a note, not a fill, as on the phone.
            play(current.entries[cell] == nil ? .clear : [.queens, .nonogram, .lightUp, .loneNumbers].contains(type) && current.entries[cell] == 0 ? .mark : .place)
        }
        // Lines that only come back as a wrong value goes away aren't newly finished.
        let groups = stepping.map { $0.cell == cell ? $0.groups : previousGroups } ?? previousGroups
        stepping = (cell, groups)
        let meaning: HapticEvent? = current.conflicts.contains(cell) ? .conflict :
            !current.completedGroups.subtracting(groups).isEmpty ? .lineComplete : nil
        verdict = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled, onBoard, !showRules else { return }
            stepping = nil
            if let meaning { play(meaning) }
        }
    }

    private func undo() {
        guard WatchPracticeAccess.isAllowed, var current = game, let cell = current.undo() else { return }
        verdict?.cancel()
        stepping = nil
        selectedCell = (type.kind.isMoveBased || type == .maze || type == .shape || (!qualified && type == .knight)) ? nil : cell
        clockArmed = true
        game = current
        if crownEditable { synchronizeCrown(); focusCrown() }
        persist()
        play(.undo)
    }

    private func persist() {
        guard WatchPracticeAccess.isAllowed, let game, let data = try? JSONEncoder().encode(TinySave(type: type, session: game)) else { return }
        if qualified { qualifiedSave=data } else { saved=data }
    }

    private func play(_ event: HapticEvent) {
        guard WatchPracticeAccess.isAllowed, hapticsEnabled else { return }
        haptics.play(event)
    }
}

/// The Watch help is a compact screen, not a scrolling system alert.
private struct TinyRulesView: View {
    let type: TinyPuzzle

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(type.title)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            TinyRulesPicture(type: type)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            Text(Self.rule(for: type))
                .font(.caption2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("tiny-rules-description")
            Divider()
            Text(type == .maze ? "Swipe to draw · Tap to remove" : type == .knight ? "Tap the next legal knight jump" : type == .shape ? "Choose · Turn · Tap anchor" : type.kind.isMoveBased
                 ? ([.sowing, .storehouse].contains(type) ? "Tap a tile or pit" : "Tap source then destination")
                 : "Tap to cycle · Crown to edit")
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityIdentifier("tiny-rules-edit")
            HStack {
                Label("Undo", systemImage: "arrow.left")
                Spacer(minLength: 2)
                Text("Menu →")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("tiny-rules-swipe")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 2)
    }

    static func rule(for type: TinyPuzzle) -> String {
        switch type {
        case .latin: "Use 1–3 once per row and column."
        case .binary: "2 suns + 2 moons per row/column. No duplicate lines."
        case .magic: "Use 1–9 once. Rows, columns and diagonals sum to 15."
        case .queens: "5 queens: one per row and column, none on a shared diagonal."
        default: type.instruction
        }
    }
}

private struct TinyRulesPicture: View {
    let type: TinyPuzzle

    var body: some View {
        switch type {
        case .latin, .magic:
            HStack(spacing: 6) {
                ForEach(type == .latin ? [1, 2, 3] : [2, 7, 6], id: \.self) { value in
                    Text("\(value)").font(.caption.weight(.bold))
                        .frame(width: 20, height: 20)
                        .background(Color.secondary.opacity(0.25), in: RoundedRectangle(cornerRadius: 4))
                }
                if type == .magic {
                    Text("= 15").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
            }
        case .binary:
            HStack(spacing: 7) {
                Image(systemName: "sun.max.fill").foregroundStyle(.yellow)
                Image(systemName: "moon.fill").foregroundStyle(.cyan)
                Image(systemName: "sun.max.fill").foregroundStyle(.yellow)
                Image(systemName: "moon.fill").foregroundStyle(.cyan)
            }
            .font(.caption)
        case .queens:
            HStack(spacing: 7) {
                Image(systemName: "crown.fill").foregroundStyle(.yellow)
                Image(systemName: "xmark").foregroundStyle(.secondary)
                Image(systemName: "xmark").foregroundStyle(.secondary)
                Image(systemName: "crown.fill").foregroundStyle(.yellow)
            }
            .font(.caption)
        default:
            PuzzleProgressGlyph(family: type.kind, size: 32)
        }
    }
}

private struct TinyBoardDisplay {
    let kind: PuzzleKind
    let size: Int
    let entries: [Int?]
    let given: Set<Int>
    let conflicts: Set<Int>
    let completed: Bool
    let rowClues: [[Int]]
    let columnClues: [[Int]]
    let inequalities: [Inequality]
    let layout: [Int]
    let cages: [Cage]
    let qualified: Bool
    let lit: Set<Int>
    let magicTotal: Int?
    init(_ game: GameSession) {
        kind = game.puzzle.kind; size = game.puzzle.size; entries = game.entries
        given = Set(game.puzzle.givens.indices.filter { game.isGiven($0) })
        conflicts = game.conflicts; completed = game.completed
        rowClues = game.puzzle.rowClues; columnClues = game.puzzle.columnClues
        inequalities = game.puzzle.inequalities; cages = game.puzzle.cages ?? []
        qualified=game.puzzle.calibratedRecipe != nil
        magicTotal=game.puzzle.magicConstant
        lit=game.puzzle.kind == .lightUp ? Rules.litCells(in:game.puzzle,entries:game.entries) : []
        if qualified,kind == .sudoku,size == 9 {
            layout=(0..<81).map { ($0 / 9 / 3) * 3 + ($0 % 9 / 3) }
        } else { layout=game.puzzle.layout ?? [] }
    }
    init(_ board: CanonicalTinyPresentation.Board) {
        kind = board.type.kind; size = board.type.size; entries = board.entries
        given = board.given; conflicts = board.conflicts; completed = board.completed
        rowClues = []; columnClues = []; inequalities = []; layout = []; cages = []; qualified=false;lit=[];magicTotal=nil
    }
}

private struct TinyBoard: View {
    let display: TinyBoardDisplay
    let width: CGFloat
    let height: CGFloat
    let selectedCell: Int?
    let tap: (Int) -> Void

    init(game: GameSession, width: CGFloat, height: CGFloat, selectedCell: Int?, tap: @escaping (Int) -> Void) {
        self.init(display: .init(game), width: width, height: height, selectedCell: selectedCell, tap: tap)
    }
    init(display: TinyBoardDisplay, width: CGFloat, height: CGFloat, selectedCell: Int?, tap: @escaping (Int) -> Void) {
        self.display = display; self.width = width; self.height = height; self.selectedCell = selectedCell; self.tap = tap
    }

    private var gap: CGFloat { display.kind == .mapColouring ? 0 : [.futoshiki, .kropki].contains(display.kind) ? 10 : 2 }
    private var left: CGFloat {
        if display.kind == .nonogram { return display.qualified ? CGFloat(max(27,(display.rowClues.map(\.count).max() ?? 0)*16)) : 27 }
        return display.kind == .skyscrapers ? 13 : 0
    }
    private var right: CGFloat { display.kind == .skyscrapers ? 13 : 0 }
    private var top: CGFloat {
        if display.kind == .nonogram { return display.qualified ? CGFloat(max(24,(display.columnClues.map(\.count).max() ?? 0)*13)) : 24 }
        return display.kind == .skyscrapers ? 13 : 0
    }
    private var bottom: CGFloat { display.kind == .skyscrapers ? 13 : 0 }
    private var cellWidth: CGFloat { max(1, (width - left - right - CGFloat(display.size - 1) * gap) / CGFloat(display.size)) }
    private var cellHeight: CGFloat { max(1, (height - top - bottom - CGFloat(display.size - 1) * gap) / CGFloat(display.size)) }
    private var cell: CGFloat { min(cellWidth, cellHeight) }

    private func center(_ index: Int) -> CGPoint {
        CGPoint(x: left + CGFloat(index % display.size) * (cellWidth + gap) + cellWidth / 2,
                y: top + CGFloat(index / display.size) * (cellHeight + gap) + cellHeight / 2)
    }
    private func midpoint(_ a: Int, _ b: Int) -> CGPoint {
        let x = center(a), y = center(b)
        return CGPoint(x: (x.x + y.x) / 2, y: (x.y + y.y) / 2)
    }

    var body: some View {
        let n = display.size
        ZStack(alignment: .topLeading) {
            VStack(spacing: gap) {
                ForEach(0..<n, id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(0..<n, id: \.self) { col in
                            tile(row * n + col)
                        }
                    }
                }
            }
            .frame(width: max(1, width - left - right), height: max(1, height - top - bottom))
            .position(x: left + max(1, width - left - right) / 2, y: top + max(1, height - top - bottom) / 2)

            clueLayer
                .allowsHitTesting(false)
        }
        .frame(width: width, height: height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(boardLabel)
    }

    private func tile(_ index: Int) -> some View {
        let value = display.entries[index]
        let given = display.given.contains(index)
        let conflict = display.conflicts.contains(index)
        let selected: Bool
        if display.kind == .mapColouring, let selectedCell, display.layout.indices.contains(selectedCell),
           display.layout.indices.contains(index) {
            selected = display.layout[index] == display.layout[selectedCell] && !display.completed
        } else if display.kind == .knightsTour && !display.qualified {
            selected = index == TinyKnightTour.previousCell(size: display.size, entries: display.entries) && !display.completed
        } else {
            selected = index == selectedCell && !display.completed
        }
        let landing = display.kind == .knightsTour && !display.qualified && TinyKnightTour.canPlace(size: display.size, entries: display.entries, cell: index)
        return Button { tap(index) } label: {
            ZStack {
                if display.kind == .mapColouring {
                    Rectangle().fill(tileColor(index, given: given))
                    if conflict { Rectangle().fill(Color.orange.opacity(0.30)) }
                    else if selected { Rectangle().fill(Color.white.opacity(0.15)) }
                } else {
                    RoundedRectangle(cornerRadius: 5).fill(tileColor(index, given: given))
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(conflict ? Color.orange : selected ? Color.cyan : landing ? Color.mint.opacity(0.85) : Color.accentColor.opacity(given ? 0.1 : 0.45),
                                      lineWidth: conflict || selected || landing ? 2 : 1)
                }
                tileContents(index, value: value, given: given)
                    .offset(y: display.cages.contains(where: { $0.cells.min() == index }) ? cellHeight * 0.13 : 0)
            }
            .frame(width: cellWidth, height: cellHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(given || display.completed || (display.kind == .knightsTour && !display.qualified && !landing))
        .accessibilityLabel("Row \(index / display.size + 1), column \(index % display.size + 1)")
        .accessibilityValue(symbol(value, index: index) + (given ? ", given" : "") + (conflict ? ", conflict" : "") + cellClue(index) + (landing ? ", legal knight landing" : ""))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("tiny-cell-\(index)")
    }

    private func tileColor(_ index: Int, given: Bool) -> Color {
        if display.kind == .mapColouring {
            let colors: [Color] = [.pink, .blue, .green, .yellow]
            guard let value = display.entries[index], (1...4).contains(value) else { return .gray.opacity(0.18) }
            return colors[value - 1].opacity(given ? 0.82 : 0.66)
        }
        if display.kind == .lightUp {
            if given { return Color.black }
            if display.lit.contains(index) { return Color.yellow.opacity(0.34) }
        }
        if display.kind == .nonogram && display.entries[index] == 1 { return .mint.opacity(0.85) }
        if display.kind == .loneNumbers && display.entries[index] == 1 { return Color.black }
        return given ? Color.secondary.opacity(0.34) : Color.accentColor.opacity(0.22)
    }

    @ViewBuilder
    private func tileContents(_ index: Int, value: Int?, given: Bool) -> some View {
        if display.kind == .mapColouring, display.layout.indices.contains(index) {
            if display.layout.firstIndex(of: display.layout[index]) == index {
                let shapes = ["circle.fill", "triangle.fill", "square.fill", "diamond.fill"]
                Image(systemName: value.flatMap { (1...4).contains($0) ? shapes[$0 - 1] : nil } ?? "circle.dotted")
                    .font(.system(size: cell * 0.37, weight: .semibold))
                    .foregroundStyle(value == 4 ? Color.black : Color.white)
                    .overlay(alignment: .topTrailing) {
                        if given { Image(systemName: "lock.fill").font(.system(size: max(6, cell * 0.20))).offset(x: 5, y: -5) }
                    }
            }
        } else if display.kind == .lightUp {
            if given, display.layout.indices.contains(index) {
                let clue = display.layout[index]
                if clue >= 0 { Text("\(clue)").font(.system(size: cell * 0.49, weight: .bold)) }
            } else if let value {
                Image(systemName: value == 1 ? "lightbulb.fill" : "xmark")
                    .foregroundStyle(value == 1 ? Color.yellow : Color.secondary)
                    .font(.system(size: cell * 0.43, weight: .semibold))
            } else { emptyDot }
        } else if display.kind == .mineLogic, display.layout.indices.contains(index) {
            MineCellArtwork(clue:display.layout[index],value:value,side:cell,bad:display.conflicts.contains(index))
        } else if display.kind == .loneNumbers, display.layout.indices.contains(index) {
            Text("\(display.layout[index])").font(.system(size: cell * 0.53, weight: .medium, design: .rounded))
                .foregroundStyle(value == 1 ? Color.secondary : Color.primary)
                .overlay {
                    if value == 0 { Circle().strokeBorder(.mint, lineWidth: 1.5).padding(3) }
                }
        } else if display.kind == .nonogram {
            if value == 0 { Image(systemName: "xmark").font(.system(size: cell * 0.35, weight: .semibold)).foregroundStyle(.secondary) }
            else if value == nil { emptyDot }
        } else if let value {
            if display.kind == .queens {
                Image(systemName: value == 1 ? "crown.fill" : "xmark")
                    .foregroundStyle(value == 1 ? Color.yellow : Color.secondary)
                    .font(.system(size: cell * (value == 1 ? 0.46 : 0.32), weight: .semibold))
            } else if display.kind == .takuzu {
                Image(systemName: value == 1 ? "sun.max.fill" : "moon.fill")
                    .foregroundStyle(value == 1 ? Color.yellow : Color.cyan)
                    .font(.system(size: cell * 0.43, weight: .semibold))
            } else {
                Text("\(value)").font(.system(size: cell * 0.53, weight: given ? .bold : .medium, design: .rounded))
            }
        } else { emptyDot }
    }

    private var emptyDot: some View {
        Circle().fill(Color.secondary.opacity(0.3)).frame(width: 4, height: 4)
    }

    @ViewBuilder
    private var clueLayer: some View {
        let n = display.size
        if (display.kind == .jigsawSudoku || display.kind == .sudoku || display.kind == .mapColouring), display.layout.count == n * n {
            boundaryPath(ids: display.layout, inset: 0)
                .stroke(Color.white.opacity(0.8), lineWidth: 2)
                .accessibilityHidden(true)
        } else if !display.cages.isEmpty {
            if display.kind == .sumCages {
                let (h,w) = display.qualified ? (n == 9 ? (3,3) : (2,3)) : (2,2)
                let boxes = (0..<(n*n)).map { ($0 / n / h) * (n / w) + ($0 % n / w) }
                boundaryPath(ids: boxes, inset: 0)
                    .stroke(Color.white.opacity(0.85), lineWidth: 2)
                    .accessibilityHidden(true)
            }
            boundaryPath(ids: cageIDs, inset: 2.5)
                .stroke(Color.yellow.opacity(0.9), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2]))
                .accessibilityHidden(true)
            ForEach(display.cages.indices, id: \.self) { i in
                let cage = display.cages[i]
                if let first = cage.cells.min() {
                    Text(cageLabel(cage))
                        .font(.system(size: max(8, min(11, cell * 0.27)), weight: .bold, design: .monospaced))
                        .foregroundStyle(.yellow)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(width: max(1, cellWidth - 8), alignment: .leading)
                        .position(x: center(first).x, y: center(first).y - cellHeight / 2 + max(8, cellHeight * 0.16))
                        .accessibilityHidden(true)
                }
            }
        } else if display.kind == .futoshiki {
            ForEach(display.inequalities.indices, id: \.self) { index in
                let clue = display.inequalities[index]
                let a = min(clue.less, clue.greater), b = max(clue.less, clue.greater)
                Text(clue.less == a ? "‹" : "›")
                    .font(.system(size: 13, weight: .heavy))
                    .rotationEffect(.degrees(b - a == n ? 90 : 0))
                    .foregroundStyle(.yellow)
                    .position(midpoint(a, b))
                    .accessibilityHidden(true)
            }
        } else if display.kind == .kropki, display.layout.count == n * n {
            ForEach(0..<(n * n), id: \.self) { index in
                if index % n < n - 1, display.layout[index] % 3 != 0 {
                    dot(display.layout[index] % 3).position(midpoint(index, index + 1))
                }
                if index / n < n - 1, display.layout[index] / 3 != 0 {
                    dot(display.layout[index] / 3).position(midpoint(index, index + n))
                }
            }.accessibilityHidden(true)
        } else if display.kind == .nonogram, display.rowClues.count == n, display.columnClues.count == n {
            ForEach(0..<n, id: \.self) { i in
                Text(clueText(display.rowClues[i], separator: " "))
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: left - 2)
                    .position(x: left / 2, y: center(i * n).y)
                    .accessibilityHidden(true)
                Text(clueText(display.columnClues[i], separator: "\n"))
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .lineLimit(display.qualified ? max(1,display.columnClues[i].count) : 2)
                    .multilineTextAlignment(.center)
                    .frame(height: top - 2)
                    .position(x: center(i).x, y: top / 2)
                    .accessibilityHidden(true)
            }
        } else if display.kind == .skyscrapers, display.rowClues.count == n, display.columnClues.count == n {
            ForEach(0..<n, id: \.self) { i in
                if display.rowClues[i].count == 2 && display.columnClues[i].count == 2 {
                    towerClue(display.rowClues[i][0]).position(x: left / 2, y: center(i * n).y)
                    towerClue(display.rowClues[i][1]).position(x: width - right / 2, y: center(i * n).y)
                    towerClue(display.columnClues[i][0]).position(x: center(i).x, y: top / 2)
                    towerClue(display.columnClues[i][1]).position(x: center(i).x, y: height - bottom / 2)
                }
            }.accessibilityHidden(true)
        }
    }

    private var cageIDs: [Int] {
        var ids = Array(repeating: -1, count: display.size * display.size)
        for (i, cage) in display.cages.enumerated() {
            for cell in cage.cells where ids.indices.contains(cell) { ids[cell] = i }
        }
        return ids
    }

    // Mark only real region/cage boundaries, never the hidden answer.
    private func boundaryPath(ids: [Int], inset: CGFloat) -> Path {
        let n = display.size
        var result = Path()
        guard ids.count == n * n else { return result }
        let pad = max(0, gap / 2 - inset)
        let w = max(0, cellWidth / 2 + pad - max(0, inset - gap / 2))
        let h = max(0, cellHeight / 2 + pad - max(0, inset - gap / 2))
        for i in ids.indices {
            let p = center(i), r = i / n, c = i % n
            let x0 = p.x - w, x1 = p.x + w, y0 = p.y - h, y1 = p.y + h
            if r == 0 || ids[i - n] != ids[i] {
                result.move(to: CGPoint(x: x0, y: y0)); result.addLine(to: CGPoint(x: x1, y: y0))
            }
            if c == 0 || ids[i - 1] != ids[i] {
                result.move(to: CGPoint(x: x0, y: y0)); result.addLine(to: CGPoint(x: x0, y: y1))
            }
            if r == n - 1 || ids[i + n] != ids[i] {
                result.move(to: CGPoint(x: x0, y: y1)); result.addLine(to: CGPoint(x: x1, y: y1))
            }
            if c == n - 1 || ids[i + 1] != ids[i] {
                result.move(to: CGPoint(x: x1, y: y0)); result.addLine(to: CGPoint(x: x1, y: y1))
            }
        }
        return result
    }

    private func cageLabel(_ cage: Cage) -> String {
        if display.kind == .sumCages || cage.cells.count == 1 { return String(cage.target) }
        let op: String = switch cage.operation {
        case .add: "+"
        case .subtract: "−"
        case .multiply: "×"
        case .divide: "÷"
        }
        return String(cage.target) + op
    }

    private func clueText(_ numbers: [Int], separator: String) -> String {
        numbers.isEmpty ? "0" : numbers.map(String.init).joined(separator: separator)
    }

    private func towerClue(_ value: Int) -> some View {
        Text(value == 0 ? "" : String(value)).font(.system(size: 10, weight: .bold, design: .monospaced))
    }

    private func dot(_ value: Int) -> some View {
        Circle().fill(value == 1 ? Color.white : Color.black)
            .overlay(Circle().strokeBorder(.white, lineWidth: 1.2))
            .frame(width: 7, height: 7)
    }

    /// VoiceOver can read the same public clues from each tile; never inspect the solution.
    private func cellClue(_ index: Int) -> String {
        let n = display.size, r = index / n, c = index % n
        if display.kind == .jigsawSudoku, display.layout.indices.contains(index) {
            return ", Irregular region \(display.layout[index] + 1)"
        }
        if display.kind == .sudoku, display.layout.indices.contains(index) {
            return ", Box \(display.layout[index] + 1)"
        }
        if display.kind == .mapColouring, display.layout.indices.contains(index) {
            return ", Region \(display.layout[index] + 1)"
        }
        if let cageIndex = display.cages.firstIndex(where: { $0.cells.contains(index) }) {
            let cage = display.cages[cageIndex]
            let (h,w) = display.qualified ? (n == 9 ? (3,3) : (2,3)) : (2,2)
            let box = display.kind == .sumCages ? ", Box \((r / h) * (n / w) + c / w + 1)" : ""
            return ", Cage \(cageIndex + 1), \(cage.operation.rawValue) target \(cage.target)" + box
        }
        if display.kind == .nonogram || display.kind == .skyscrapers {
            guard display.rowClues.indices.contains(r), display.columnClues.indices.contains(c) else { return "" }
            return ", Row clues " + clueText(display.rowClues[r], separator: ", ") +
                   ", Column clues " + clueText(display.columnClues[c], separator: ", ")
        }
        if display.kind == .futoshiki {
            return display.inequalities.filter { $0.less == index || $0.greater == index }.map { q in
                let other = q.less == index ? q.greater : q.less
                return ", " + (q.less == index ? "less than" : "greater than") + " row \(other/n+1) column \(other%n+1)"
            }.joined()
        }
        if display.kind == .kropki, display.layout.count == n * n {
            var clues: [String] = []
            func append(_ value: Int, _ direction: String) {
                clues.append(direction + " " + (value == 1 ? "white dot" : value == 2 ? "black dot" : "no dot"))
            }
            if c > 0 { append(display.layout[index - 1] % 3, "left") }
            if c + 1 < n { append(display.layout[index] % 3, "right") }
            if r > 0 { append(display.layout[index - n] / 3, "above") }
            if r + 1 < n { append(display.layout[index] / 3, "below") }
            return ", " + clues.joined(separator: ", ")
        }
        return ""
    }

    private var boardLabel: String {
        if display.qualified {
            let target=display.magicTotal.map { " Every line totals \($0)." } ?? ""
            return display.kind.displayName + ". " + display.kind.rules.joined(separator: ". ") + target
        }
        return switch display.kind {
        case .takuzu: "Two suns and two moons per line; no identical lines"
        case .magicSquare: "Each number from 1 to 9 once; every row, column and diagonal adds up to 15"
        case .queens: "Five queens, one in each row and column, none sharing a diagonal"
        case .nonogram: "Fill the squares matching the row and column clues"
        case .lightUp: "Light each open square; numbered walls count bulbs"
        case .loneNumbers: "Shade repeats; keep remaining squares connected"
        case .futoshiki: "Numbers once per line, obey every inequality"
        case .kropki: "Numbers once per line, obey every dot and gap"
        case .skyscrapers: "Numbers once per line, count visible towers"
        case .cageMath: "One through three per line; follow each cage operation and target"
        case .jigsawSudoku: "One through four per row, column, and outlined region"
        case .sudoku: "One through four per row, column and two by two box"
        case .mapColouring: "Colour each region; neighbouring regions must differ"
        case .knightsTour: "Fill the next missing number with a legal knight jump"
        case .sumCages: "One through four per row, column and box; follow each cage total"
        default: "Each row and column contains 1, 2, 3"
        }
    }

    private func symbol(_ value: Int?, index: Int) -> String {
        if display.kind == .lightUp, display.given.contains(index), display.layout.indices.contains(index) {
            return display.layout[index] >= 0 ? "Wall \(display.layout[index])" : "Wall"
        }
        if display.kind == .mineLogic, display.layout.indices.contains(index) {
            return MineCellArtwork.spoken(clue:display.layout[index],value:value)
        }
        if display.kind == .loneNumbers, display.layout.indices.contains(index) {
            return "\(display.layout[index]), " + (value == 1 ? "Shaded" : value == 0 ? "Kept" : "Unmarked")
        }
        guard let value else { return "Empty" + (display.kind == .lightUp && display.lit.contains(index) ? ", lit" : "") }
        switch display.kind {
        case .takuzu: return value == 1 ? "Sun" : "Moon"
        case .queens: return value == 1 ? "Queen" : "Cross"
        case .nonogram: return value == 1 ? "Filled" : "Cross"
        case .lightUp: return value == 1 ? "Bulb" : "Cross" + (display.lit.contains(index) ? ", lit" : "")
        case .mapColouring: return (1...4).contains(value) ? ["Pink circle", "Blue triangle", "Green square", "Gold diamond"][value - 1] : "Empty"
        default: return String(value)
        }
    }
}
