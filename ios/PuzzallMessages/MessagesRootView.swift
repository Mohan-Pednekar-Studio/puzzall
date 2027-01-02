import PuzzallKit
import SwiftUI

struct MessagesRootView: View {
    @Bindable var model: MessagesModel
    @State private var confirmGiveUp = false

    var body: some View {
        ZStack {
            StarfieldBackground(accent: (model.match?.puzzle.kind ?? model.kind).color)
            if model.session != nil, model.result == nil, model.isExpanded {
                // No scroll view round a board in play: a drag across it paints.
                VStack(spacing: 0) {
                    content
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 12)
            } else {
                ScrollView {
                    content
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .foregroundStyle(.white)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                model.tick()
            }
        }
        .confirmationDialog("Give up?", isPresented: $confirmGiveUp, titleVisibility: .visible) {
            Button("Give up", role: .destructive) { model.giveUp() }
            Button("Keep playing", role: .cancel) {}
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.loading {
            ProgressView()
        } else {
            screen
        }
    }

    @ViewBuilder
    private var screen: some View {
        switch model.screen {
        case .compose: compose
        case .match(let match): game(match)
        case .unsupported:
            VStack(spacing: 12) {
                Text("Open Puzzall to see this message. It may need a newer version.")
                    .multilineTextAlignment(.center)
                newButton
            }
            .padding(.horizontal, 24)
        }
    }

    private var compose: some View {
        VStack(spacing: 14) {
            Text("Send a puzzle").font(.title3.bold())
            HStack {
                Picker("Puzzle", selection: $model.kind) {
                    ForEach(PuzzleKind.releasedKindsV1, id: \.self) { Text($0.displayName).tag($0) }
                }
                Picker("Level", selection: $model.difficulty) {
                    ForEach(SharedPuzzle.levels, id: \.self) { Text($0.displayName).tag($0) }
                }
            }
            .pickerStyle(.menu)
            .tint(model.kind.color)
            mainButton("Play first, then send", symbol: "flag.checkered") { model.playFirst() }
            Button("Just send it") { model.challenge() }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("messages-send")
            Text("New races have free corrections. Both players need the current version of Puzzall.").font(.caption)
            failure
        }
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func game(_ match: FriendMatch) -> some View {
        VStack(spacing: 12) {
            Text(MatchLink.caption(for: match)).font(.headline)
            if model.building {
                ProgressView()
            } else if let result = model.result {
                finished(match, mine: result)
            } else if let session = model.session {
                HStack {
                    Text(session.effectiveElapsed.clockString)
                        .font(.title3.monospacedDigit().weight(.semibold))
                        .accessibilityLabel("Time, \(session.effectiveElapsed.clockString)")
                    Spacer()
                    Button("Give up") { confirmGiveUp = true }
                }
                .padding(.horizontal, 16)
                if model.isExpanded {
                    FriendBoard(session: session, input: $model.input, perform: model.perform)
                } else {
                    mainButton("Back to the board", symbol: "arrow.up.left.and.arrow.down.right") { model.expand() }
                }
            } else if model.canPlay {
                if let theirs = match.creatorResult {
                    Text(theirs.solved ? "Time to beat: \(MatchLink.time(theirs))" : "They didn't finish it.")
                        .font(.headline.monospacedDigit())
                }
                Text("Start begins a timer that keeps running, even if you leave.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                mainButton("Start", symbol: "flag.checkered") { model.start() }
                newButton
            } else {
                status(match)
            }
        }
    }

    private func finished(_ match: FriendMatch, mine: FriendMatch.Result) -> some View {
        VStack(spacing: 12) {
            Text(mine.solved ? "Solved in \(MatchLink.time(mine))" : "Not solved")
                .font(.title2.bold().monospacedDigit())
            if let reply = model.reply, reply.winner != nil {
                Text(headline(reply)).font(.headline)
            }
            mainButton("Add to message", symbol: "paperplane.fill") {
                model.sendResult(image: BubbleArt.image(for: match.puzzle.kind))
            }
            failure
            newButton
        }
        .padding(.horizontal, 16)
    }

    /// A match with no turn left for this player.
    private func status(_ match: FriendMatch) -> some View {
        VStack(spacing: 12) {
            Text(headline(match))
                .font(.title3.bold())
                .multilineTextAlignment(.center)
            Text(MatchLink.subcaption(for: match))
                .font(.subheadline.monospacedDigit())
            newButton
        }
        .padding(.horizontal, 24)
    }

    private func headline(_ match: FriendMatch) -> String {
        guard match.isFinished else { return "Waiting for your friend" }
        guard let winner = match.winner else {
            guard match.creatorResult == nil else { return "No winner" }
            return match.responder.map(model.isMe) == true ? "You've played it" : "They've played it"
        }
        return model.isMe(winner) ? "You won" : "They won"
    }

    private var newButton: some View {
        Button("New puzzle") { model.newPuzzle() }.buttonStyle(.bordered)
    }

    @ViewBuilder
    private var failure: some View {
        if model.failed {
            Text("Couldn't add it to the message. Try again.").font(.caption)
        }
    }

    private func mainButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(model.match?.puzzle.kind.color ?? model.kind.color, in: Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}
