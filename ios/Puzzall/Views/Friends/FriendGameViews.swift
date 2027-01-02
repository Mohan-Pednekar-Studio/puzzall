import CryptoKit
import GameKit
import PuzzallKit
import SwiftUI

/// Only the account which started a run can reopen it. Old unowned keys cannot
/// establish provenance, so they are left untouched and never imported automatically.
enum TurnRaceSaveKey {
    static func make(owner: String, target: String, kind: String) -> String {
        let input = "\(owner.utf8.count):\(owner)\(target.utf8.count):\(target)"
        let digest = SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
        return "puzzall.friend-run.v2.\(kind).\(digest)"
    }

    /// An acknowledged send may clear only the bytes captured for that send.
    /// A reopened or overwritten run survives a late completion.
    static func removeIfUnchanged(key: String, expected: Data?, defaults: UserDefaults = .standard) {
        guard let expected, defaults.data(forKey: key) == expected else { return }
        defaults.removeObject(forKey: key)
    }
}

/// A race against a friend's time, turn by turn. The board waits behind Start, and the clock then
/// runs in real time until the solve, as a league try does.
struct TurnRaceScreen: View {
    enum Purpose {
        /// Play first, then send the time to beat.
        case challenge(GKPlayer)
        /// Answer a game a friend sent.
        case reply(TurnMatches.Item)
        /// Dev mode: nothing is sent.
        case practice
    }

    let puzzle: SharedPuzzle
    let purpose: Purpose
    @Environment(\.dismiss) private var dismiss
    @State private var session: GameSession?
    @State private var input = BoardInput()
    @State private var result: FriendMatch.Result?
    @State private var sending = false
    @State private var sent = false
    @State private var confirmGiveUp = false
    @State private var origin = GameCenter.accountScope

    private var scope: SocialAccountScope? {
        if case .reply(let item) = purpose { return item.scope }
        return origin
    }

    private var canPlay: Bool {
        if case .practice = purpose { return true }
        return scope.map { GameCenter.isCurrent($0) } == true
    }

    /// Where an unfinished or unsent run waits, so leaving keeps the board and never stops the
    /// clock, and a bad run can't be quietly dropped.
    private var saveKey: String? {
        guard let scope else { return nil }
        switch purpose {
        case .reply(let item): return TurnRaceSaveKey.make(owner: scope.identity, target: item.id, kind: "reply")
        case .challenge(let friend): return TurnRaceSaveKey.make(owner: scope.identity, target: friend.gamePlayerID, kind: "challenge")
        case .practice: return nil
        }
    }

    /// The puzzle of a run started by this exact account and not yet sent.
    static func pendingChallenge(for friend: GKPlayer, scope: SocialAccountScope?) -> SharedPuzzle? {
        guard let scope, GameCenter.isCurrent(scope) else { return nil }
        return UserDefaults.standard.data(forKey: TurnRaceSaveKey.make(owner: scope.identity, target: friend.gamePlayerID, kind: "challenge"))
            .flatMap { try? JSONDecoder().decode(Saved.self, from: $0) }?.puzzle
    }

    private struct Saved: Codable {
        var puzzle: SharedPuzzle
        var started: Date
        var session: GameSession
        var result: FriendMatch.Result?
        var legacyPenalty: Bool?
    }

    @State private var started: Date?

    var body: some View {
        NavigationStack {
            ZStack {
                StarfieldBackground(accent: puzzle.kind.color)
                if !canPlay {
                    VStack(spacing: 10) {
                        Text("Game Center account changed.")
                        Button("Close") { dismiss() }.buttonStyle(.bordered)
                    }
                } else if let result {
                    finished(result)
                } else if let session {
                    VStack(spacing: 12) {
                        header(session)
                        FriendBoard(session: session, input: $input, perform: perform)
                        Spacer(minLength: 0)
                    }
                } else {
                    startCard
                }
            }
            .navigationTitle(puzzle.kind.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if session != nil && result == nil {
                        Button("Give up") { confirmGiveUp = true }
                    }
                }
            }
            .sheet(isPresented: $confirmGiveUp) {
                GameDialogPanel(title: "Give up?", symbol: "flag.slash", tint: .orange,
                                identifier: "friend-give-up-dialog", close: { confirmGiveUp = false }) {
                    Text("This run ends without a solve.").font(.subheadline)
                    GameDialogAction(title: "Give up", symbol: "flag.slash", tint: .orange) {
                        confirmGiveUp = false
                        guard result == nil, session != nil else { return }
                        end(solved: false)
                    }
                    GameDialogAction(title: "Keep playing", primary: false) { confirmGiveUp = false }
                }
            }
            .interactiveDismissDisabled(canPlay && session != nil && !sent)
            .onChange(of: GameCenter.shared.accountRevision) { _, _ in
                if !canPlay { dismiss() }
            }
            .task { restore() }
            .task(id: started) {
                while !Task.isCancelled, started != nil, result == nil {
                    try? await Task.sleep(for: .seconds(1))
                    tick()
                }
            }
        }
    }

    private var startCard: some View {
        VStack(spacing: 14) {
            Text("\(puzzle.difficulty.displayName). Start begins a continuous timer, even if you leave.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
            if case .reply(let item) = purpose, let theirs = item.match.creatorResult {
                Text(theirs.solved ? "Time to beat: \(TimeInterval(theirs.seconds).clockString)" : "They didn't finish it.")
                    .font(.headline.monospacedDigit())
            }
            Button {
                start()
            } label: {
                Label("Start", systemImage: "flag.checkered")
                    .font(.title3.bold())
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(puzzle.kind.color, in: Capsule())
            }
            .buttonStyle(PressableStyle())
            .accessibilityIdentifier("friend-start")
        }
        .padding(24)
    }

    private func header(_ session: GameSession) -> some View {
        Text(session.effectiveElapsed.clockString)
            .font(.title3.monospacedDigit().weight(.semibold))
            .accessibilityLabel("Time, \(session.effectiveElapsed.clockString)")
    }

    private func finished(_ result: FriendMatch.Result) -> some View {
        VStack(spacing: 14) {
            Text(result.solved ? "Solved in \(TimeInterval(result.seconds).clockString)" : "Not solved")
                .font(.title2.bold().monospacedDigit())
            if case .practice = purpose {
                Text("Practice: nothing was sent.").font(.subheadline)
            } else if sent {
                Text("Sent.").font(.subheadline)
            } else if sending {
                ProgressView()
            } else {
                Button("Send") { send(result) }.buttonStyle(.borderedProminent)
            }
            Button("Done") { dismiss() }.buttonStyle(.bordered)
        }
        .padding(24)
    }

    private func start() {
        guard canPlay, let board = puzzle.puzzle() else { return }
        let legacy: Bool
        if case .reply(let item) = purpose { legacy = item.match.usesLegacyRacePenalty } else { legacy = false }
        session = GameSession(puzzle: board, legacyRacePenalty: legacy)
        started = .now
        keep()
        Haptics.shared.play(.countdownGo)
    }

    private func restore() {
        guard canPlay, session == nil, result == nil, let saveKey,
              let data = UserDefaults.standard.data(forKey: saveKey),
              let saved = try? JSONDecoder().decode(Saved.self, from: data), saved.puzzle == puzzle else { return }
        var restored = saved.session
        let legacy: Bool
        if case .reply(let item) = purpose { legacy = item.match.usesLegacyRacePenalty }
        else { legacy = saved.legacyPenalty ?? true }
        if legacy { restored.identifyLegacyRacePenalty() }
        session = restored
        started = saved.started
        result = saved.result
        if result == nil, saved.session.completed {
            end(solved: true)
        } else {
            tick()
        }
    }

    private func keep() {
        guard canPlay, let saveKey, let started, let session,
              let data = try? JSONEncoder().encode(Saved(puzzle: puzzle, started: started, session: session, result: result, legacyPenalty: session.hasLegacyRacePenalty)) else { return }
        UserDefaults.standard.set(data, forKey: saveKey)
    }

    private func tick() {
        guard canPlay, let started, var s = session, !s.completed, result == nil else { return }
        s.elapsed = Date.now.timeIntervalSince(started)
        session = s
    }

    private func perform(_ action: CanonicalBoardAction) -> Bool {
        tick()
        guard canPlay, result == nil, let session, let next = action.played(on: session) else { return false }
        self.session = next
        keep()
        if next.completed {
            end(solved: true)
            Haptics.shared.play(.solved)
        }
        return true
    }

    private func end(solved: Bool) {
        guard canPlay, let session else { return }
        let time = min(Int(session.effectiveElapsed.rounded()), FriendMatch.seconds.upperBound)
        let outcome = FriendMatch.Result(seconds: time, solved: solved)
        result = outcome
        keep()
        if case .practice = purpose { return }
        send(outcome)
    }

    private func send(_ outcome: FriendMatch.Result) {
        guard !sending, !sent, let scope, GameCenter.isCurrent(scope) else { return }
        sending = true
        // Held here: the screen may be closed before the send finishes.
        let key = saveKey
        let savedAtSend = key.flatMap { UserDefaults.standard.data(forKey: $0) }
        let legacyPenalty = session?.hasLegacyRacePenalty == true
        Task {
            guard GameCenter.isCurrent(scope) else { return }
            let me = scope.identity
            var delivered = false
            switch purpose {
            case .challenge(let friend):
                delivered = await TurnMatches.shared.send(.race(puzzle, from: me, result: outcome, legacyPenalty: legacyPenalty), to: friend, scope: scope)
            case .reply(let item):
                var match = item.match
                if (try? match.record(outcome, by: me)) != nil {
                    delivered = await TurnMatches.shared.finish(item, with: match)
                }
            case .practice:
                break
            }
            if delivered, let key { TurnRaceSaveKey.removeIfUnchanged(key: key, expected: savedAtSend) }
            guard GameCenter.isCurrent(scope) else { return }
            sent = delivered
            sending = false
        }
    }
}

/// A friend's board, with the hints you can send back: a direction and nothing else.
struct HelpAnswerScreen: View {
    let match: FriendMatch
    /// Nil in dev mode's preview.
    let item: TurnMatches.Item?
    @Environment(\.dismiss) private var dismiss
    @State private var choice: FriendHint?
    @State private var sending = false
    @State private var failed = false
    @State private var puzzle: Puzzle?
    @State private var loaded = false
    private var canView: Bool { item.map { GameCenter.isCurrent($0.scope) } ?? true }

    var body: some View {
        NavigationStack {
            ZStack {
                StarfieldBackground(accent: match.puzzle.kind.color)
                if !canView {
                    Button("Close") { dismiss() }.buttonStyle(.bordered)
                } else if let puzzle, let session = match.askerSession(puzzle) {
                    VStack(spacing: 14) {
                        PuzzleBoard(session: session, conflicts: session.conflicts,
                                    hintCells: Set(choice?.cells(for: puzzle) ?? []))
                            .allowsHitTesting(false)
                            .frame(maxWidth: 640)
                        Picker("Where should they look?", selection: $choice) {
                            Text("Choose a place").tag(FriendHint?.none)
                            ForEach(FriendHint.choices(for: puzzle), id: \.self) { hint in
                                Text(hint.text(for: puzzle)).tag(FriendHint?.some(hint))
                            }
                        }
                        if failed { Text("Couldn't send. Try again.").font(.caption) }
                        Button("Send hint") { send() }
                            .buttonStyle(.borderedProminent)
                            .disabled(choice == nil || sending)
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                } else if loaded {
                    Text("This version of Puzzall can't open that puzzle.").padding()
                } else {
                    ProgressView()
                }
            }
            .task {
                guard canView else { return }
                puzzle = match.puzzle.puzzle()
                loaded = true
            }
            .onChange(of: GameCenter.shared.accountRevision) { _, _ in
                if !canView { dismiss() }
            }
            .navigationTitle("Give a hint")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }

    private func send() {
        guard let choice else { return }
        guard let item else {
            dismiss()
            return
        }
        let scope = item.scope
        guard GameCenter.isCurrent(scope) else { dismiss(); return }
        sending = true
        failed = false
        Task {
            guard GameCenter.isCurrent(scope) else { return }
            var answered = match
            let delivered: Bool
            if (try? answered.answer(choice, by: scope.identity)) != nil {
                delivered = await TurnMatches.shared.finish(item, with: answered)
            } else {
                delivered = false
            }
            guard GameCenter.isCurrent(scope) else { return }
            if delivered {
                Haptics.shared.play(.confirm)
                dismiss()
            } else {
                failed = true
            }
            sending = false
        }
    }
}

/// The live race: the countdown, your board and how far the other player is.
struct LiveRaceScreen: View {
    @State var controller: LiveRaceController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                StarfieldBackground(accent: controller.race.puzzle?.kind.color ?? .purple)
                VStack(spacing: 12) {
                    status
                    if let left = controller.countdown {
                        Spacer()
                        Text("\(left)")
                            .font(.system(size: 96, weight: .heavy, design: .rounded).monospacedDigit())
                            .accessibilityLabel("Starting in \(left)")
                        Spacer()
                    } else if let session = controller.session {
                        FriendBoard(session: session, input: Binding(get: { controller.input }, set: { controller.input = $0 }),
                                    locked: controller.isLocked, perform: controller.perform)
                        Spacer(minLength: 0)
                    } else if controller.race.phase != .over {
                        Spacer()
                        ProgressView("Waiting for \(controller.opponentName)…")
                        Spacer()
                    } else {
                        Spacer()
                    }
                }
            }
            .navigationTitle(controller.race.puzzle?.kind.displayName ?? "Live race")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Leave") { dismiss() } } }
            .task { controller.begin() }
            .onDisappear { controller.leave() }
        }
        .interactiveDismissDisabled()
    }

    private var status: some View {
        VStack(spacing: 4) {
            if let outcome = controller.race.outcome {
                Text(outcome == .won ? "You won" : outcome == .lost ? "\(controller.opponentName) won" : "A tie")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
            } else if controller.race.isUnanswered {
                Text("\(controller.opponentName) didn't answer.").font(.headline)
            } else if controller.race.isIncompatible {
                Text("\(controller.opponentName) needs to update Puzzall.").font(.headline)
            } else if let theirs = controller.race.theirSeconds {
                Text("\(controller.opponentName) finished in \(TimeInterval(theirs).clockString)")
                    .font(.headline.monospacedDigit())
            } else if controller.session != nil {
                ProgressView(value: controller.race.opponentProgress) {
                    Text(controller.opponentName).font(.caption)
                }
                .padding(.horizontal, 24)
            }
            if let session = controller.session {
                Text(TimeInterval(controller.race.mySeconds.map(Double.init) ?? session.effectiveElapsed).clockString)
                    .font(.title3.monospacedDigit().weight(.semibold))
            }
        }
    }
}
