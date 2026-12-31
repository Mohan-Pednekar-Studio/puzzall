import PuzzleCore
import SwiftUI
import WatchConnectivity

/// Sends the Watch what its complications show. Only the latest numbers matter, so it uses the
/// application context, which the system delivers when it can.
@MainActor
final class WatchGlanceSender: NSObject, WCSessionDelegate {
    static let shared = WatchGlanceSender()
    private var latest: Data?

    func send(_ snapshot: GlanceSnapshot) {
        latest = try? JSONEncoder().encode(snapshot)
        flush()
    }

    private func flush() {
        guard WCSession.isSupported(), let latest else { return }
        let session = WCSession.default
        // One delegate per app: when the online Watch relay has it, leave it there.
        if session.delegate == nil { session.delegate = self }
        guard session.activationState == .activated else {
            session.activate()
            return
        }
        guard session.isPaired, session.isWatchAppInstalled else { return }
        // Best effort: the next change or return to the app sends again.
        try? session.updateApplicationContext([GlanceShare.contextKey: latest])
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated else { return }
        Task { @MainActor in flush() }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    /// The Watch app was just installed, or another Watch was paired.
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in flush() }
    }
}

/// Keeps the Watch's complications showing what the save says. No haptic: nothing was touched.
struct WatchSync: ViewModifier {
    @Environment(ProgressStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    /// This week's rivals, kept so a spent Photon doesn't build them again.
    @State private var rivals: (key: String, field: [LeagueRival])?

    private struct Inputs: Equatable {
        /// Everything but the standing, which needs the rivals. Comparing the snapshot, not the
        /// raw bank, keeps a full bank from looking new at every reading.
        let snapshot: GlanceSnapshot
        let league: LeagueState
        let day: DayKey
        let ends: Date
        let active: Bool
    }

    private var inputs: Inputs {
        let day = store.currentGameDay
        var league = store.league
        league.join(today: day)
        let week = league.week ?? LeagueWeek(containing: day)
        let snapshot = GlanceSnapshot(today: WidgetSnapshot(store), photons: store.tokensNow, standing: nil)
        return Inputs(snapshot: snapshot, league: league, day: day,
                      ends: store.leagueBoundary(week.next.monday), active: scenePhase == .active)
    }

    func body(content: Content) -> some View {
        let inputs = inputs
        content.task(id: inputs) { await publish(inputs) }
    }

    private func publish(_ inputs: Inputs) async {
        let state = inputs.league
        var field: [LeagueRival]?
        if state.hasJoined, !state.rulesVersion.isScoreBased {
            let week = state.week ?? LeagueWeek(containing: inputs.day)
            let league = state.league
            let version = state.rulesVersion
            let key = "\(week)-\(league.rawValue)-\(version.rawValue)"
            if let rivals, rivals.key == key {
                field = rivals.field
            } else {
                let built = await Task.detached(priority: .utility) {
                    LeagueField.rivals(week: week, league: league, version: version)
                }.value
                let group = LeagueField.group(players: [], rivals: built)
                rivals = (key, group)
                field = group
            }
        }
        guard !Task.isCancelled else { return }
        var snapshot = inputs.snapshot
        snapshot.standing = GlanceSnapshot.Standing(state: state, today: inputs.day, field: field,
                                                    ends: inputs.ends, practice: true)
        WatchGlanceSender.shared.send(snapshot)
    }
}
