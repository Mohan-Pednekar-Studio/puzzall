import Observation
import PuzzallKit
import SwiftUI
import WatchConnectivity
import WatchKit

/// Friends waiting for a hint or an answer to a challenge, as the iPhone tells it. Held in memory only.
@MainActor
@Observable
final class WatchFriendHints {
    private var waiting = WatchWaiting()
    var requests: [WatchHintRequest] { waiting.requests }
    var challenges: [WatchChallenge] { waiting.challenges }

    func refresh() async {
        let read = waiting.begin()
        var reply = await ask(.waiting)
        // An iPhone app from before challenges answers only the older question.
        if reply == nil, !Task.isCancelled { reply = await ask(.list) }
        // Opening a request cancels this read: the hint rows stay as they were.
        waiting.finish(reply, of: read, cancelled: Task.isCancelled)
    }

    func clearChallenges() { waiting.clearChallenges() }

    func remove(_ id: String) { waiting.remove(request: id) }

    /// Nil when the iPhone can't be reached.
    func ask(_ question: WatchHintAsk) async -> WatchHintReply? {
        guard WCSession.isSupported() else { return nil }
        WatchGlanceStore.shared.activate()
        let session = WCSession.default
        // The first open can get here before the session is up.
        for _ in 0..<20 where session.activationState != .activated || !session.isReachable {
            if Task.isCancelled { return nil }
            try? await Task.sleep(for: .milliseconds(250))
        }
        guard session.activationState == .activated, session.isReachable else { return nil }
        return await withCheckedContinuation { continuation in
            session.sendMessage(WatchHintLink.message(question)) { reply in
                continuation.resume(returning: WatchHintLink.value(WatchHintReply.self, in: reply))
            } errorHandler: { _ in
                continuation.resume(returning: nil)
            }
        }
    }
}

/// A row for each request and challenge waiting, above the iPhone's numbers. Nothing shows when nobody is.
struct WatchFriendHintsSection: View {
    @State private var hints = WatchFriendHints()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 4) {
            // Keeps the section alive while it has no rows, so it can ask.
            Color.clear.frame(height: 0)
            ForEach(hints.requests) { request in
                // Navigation: no haptic.
                NavigationLink { WatchHintView(request: request, hints: hints) } label: {
                    Label("\(request.friend) needs a hint", systemImage: "person.2.fill")
                        .font(.caption2)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .accessibilityIdentifier("tiny-friend-hint")
            }
            ForEach(hints.challenges) { challenge in
                // Navigation: no haptic.
                NavigationLink { WatchChallengeView(challenge: challenge, hints: hints) } label: {
                    Label("\(challenge.friend) sent a challenge", systemImage: "flag.checkered")
                        .font(.caption2)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .accessibilityIdentifier("tiny-friend-challenge")
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await hints.refresh() }
            else { hints.clearChallenges() }
        }
    }
}

/// A challenge is a timed race, so it is only played on the iPhone: this says where.
struct WatchChallengeView: View {
    let challenge: WatchChallenge
    let hints: WatchFriendHints
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    /// False once cleared: the friend and puzzle are no longer shown.
    private var listed: Bool { hints.challenges.contains(challenge) }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if listed {
                    Text(challenge.title).font(.headline)
                    Text("To play, open Puzzall on your iPhone, then Profile and Friends.")
                        .font(.caption2)
                }
            }
            .multilineTextAlignment(.center)
        }
        .navigationTitle(listed ? challenge.friend : "Puzzall")
        // The iPhone's account can change while the Watch is away.
        .onChange(of: scenePhase) { _, phase in
            guard phase != .active else { return }
            hints.clearChallenges()
            dismiss()
        }
    }
}

/// The friend's board and the places to point them to. One pick, confirmed, sends it.
struct WatchHintView: View {
    let request: WatchHintRequest
    let hints: WatchFriendHints
    @Environment(\.dismiss) private var dismiss
    @AppStorage("tiny-haptics") private var hapticsEnabled = true
    @State private var haptics = WatchHaptics()
    @State private var board: UIImage?
    @State private var loading = true
    @State private var picked: WatchHintRequest.Choice?
    @State private var sending = false
    @State private var problem: String?
    /// Closed or signed out: there is nothing to send to.
    @State private var closed = false

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text(request.title).font(.caption2).foregroundStyle(.secondary)
                if let board {
                    Image(uiImage: board).resizable().scaledToFit()
                        .accessibilityLabel("Their board")
                } else if loading {
                    ProgressView()
                }
                if let problem { Text(problem).font(.caption2).multilineTextAlignment(.center) }
                if sending { ProgressView() }
                ForEach(request.choices, id: \.hint) { choice in
                    Button(choice.label) { picked = choice }
                        .disabled(sending || closed)
                }
            }
        }
        .navigationTitle(request.friend)
        .confirmationDialog("Send to \(request.friend)?",
                            isPresented: Binding(get: { picked != nil }, set: { if !$0 { picked = nil } }),
                            presenting: picked) { choice in
            Button("Send \(choice.label)") { send(choice) }
        }
        .task {
            let reply = await hints.ask(.board(id: request.id))
            guard !Task.isCancelled else { return }
            if case .board(let data) = reply { board = UIImage(data: data) }
            else { show(reply, otherwise: "Couldn't load their board.") }
            loading = false
        }
    }

    private func send(_ choice: WatchHintRequest.Choice) {
        guard !sending else { return }
        sending = true
        problem = nil
        Task {
            let reply = await hints.ask(.answer(id: request.id, hint: choice.hint))
            sending = false
            switch reply {
            case .sent:
                if hapticsEnabled { haptics.play(.confirm) }
                dismiss()
                hints.remove(request.id)
                return
            default: show(reply, otherwise: "Couldn't send. Try again.")
            }
        }
    }

    private func show(_ reply: WatchHintReply?, otherwise: String) {
        switch reply {
        case .gone: problem = "This request is closed."; closed = true
        case .signedOut: problem = "Open Puzzall on your iPhone and sign in to Game Center."; closed = true
        case nil: problem = "Your iPhone isn't in reach."
        default: problem = otherwise
        }
    }
}
