import Observation
import PuzzleCore
import SwiftUI
import WatchConnectivity

/// Sends the Watch what its complications show. Only the latest numbers matter, so it uses the
/// application context, which the system delivers when it can.
@MainActor
@Observable
final class WatchGlanceSender: NSObject, WCSessionDelegate {
    static let shared = WatchGlanceSender()
    /// True once a paired Watch with the app can be sent to; nothing is built for anyone else.
    private(set) var hasWatch = false
    /// The last standing sent, so a relaunch of the rivals doesn't blank the complication.
    @ObservationIgnored private(set) var standing: GlanceSnapshot.Standing?
    @ObservationIgnored private var latest: Data?

    /// Session transitions revoke presentation eligibility without sending any context.
    func invalidateAvailability() {
        if hasWatch { hasWatch = false }
    }

    func activate() {
        guard WCSession.isSupported() else { invalidateAvailability(); return }
        let session = WCSession.default
        // One delegate per app: when the online Watch relay has it, leave it there.
        if session.delegate == nil { session.delegate = self }
        if session.activationState != .activated {
            invalidateAvailability()
            session.activate()
        } else { flush() }
    }

    func send(_ snapshot: GlanceSnapshot) {
        standing = snapshot.standing
        latest = try? JSONEncoder().encode(snapshot)
        flush()
    }

    /// Also called by the online relay when it holds the delegate.
    func flush() {
        guard WCSession.isSupported() else { invalidateAvailability(); return }
        let session = WCSession.default
        let ready = session.activationState == .activated && session.isPaired && session.isWatchAppInstalled
        if ready != hasWatch { hasWatch = ready }
        guard ready, let latest else { return }
        // Best effort: the next change or return to the app sends again.
        try? session.updateApplicationContext([GlanceShare.contextKey: latest])
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in
            if activationState == .activated && error == nil { flush() }
            else { invalidateAvailability() }
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {
        Task { @MainActor in invalidateAvailability() }
    }

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        Task { @MainActor in
            invalidateAvailability()
            session.activate()
        }
    }

    /// A friend's hint request, asked about or answered from the Watch. The message may have woken
    /// the app, so the system is asked for the time to reach Game Center.
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        let ask = WatchHintLink.value(WatchHintAsk.self, in: message)
        Task { @MainActor in
            guard let ask else { replyHandler([:]); return }
            var time = UIBackgroundTaskIdentifier.invalid
            var replied = false
            // One reply, and the time handed back, whether the work or the expiry comes first.
            @MainActor func finish(_ reply: WatchHintReply) {
                if !replied {
                    replied = true
                    replyHandler(WatchHintLink.message(reply))
                }
                guard time != .invalid else { return }
                UIApplication.shared.endBackgroundTask(time)
                time = .invalid
            }
            time = UIApplication.shared.beginBackgroundTask(withName: "Watch friend hint") {
                MainActor.assumeIsolated { finish(.failed) }
            }
            finish(await WatchFriendHints.reply(to: ask))
        }
    }

    /// The Watch app was just installed, or another Watch was paired.
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in flush() }
    }
}

/// Keeps the Watch's complications showing what the save says. No haptic: nothing was touched.
struct WatchSync: ViewModifier {
    @Environment(ProgressStore.self) private var store
    @Environment(CanonicalSoloAuthority.self) private var authority: CanonicalSoloAuthority?
    @Environment(\.scenePhase) private var scenePhase
    /// This week's rivals, building or built, so nothing builds them twice.
    @State private var rivals: (key: String, task: Task<[LeagueRival], Never>)?
    /// The sky last built, kept while what it's made from is unchanged.
    @State private var builtSky: (source: ProgressStore.SkySource, sky: PublicSky)?

    private struct Inputs: Equatable {
        /// Everything but the standing, which needs the rivals. Comparing the snapshot, not the
        /// raw bank, keeps a full bank from looking new at every reading.
        let snapshot: GlanceSnapshot
        let league: LeagueState
        let day: DayKey
        let ends: Date
        /// An account's ranked league has no simulated place to send.
        let practice: Bool
        /// Nil without a Watch, so the sky is never read for anyone else.
        let sky: ProgressStore.SkySource?
        let hasWatch: Bool
    }

    private var inputs: Inputs {
        let day = store.currentGameDay
        var league = store.league
        league.join(today: day)
        let week = league.week ?? LeagueWeek(containing: day)
        let snapshot = GlanceSnapshot(today: WidgetSnapshot(store), photons: store.tokensNow, standing: nil)
        let hasWatch = WatchGlanceSender.shared.hasWatch
        return Inputs(snapshot: snapshot, league: league, day: day,
                      ends: store.leagueBoundary(week.next.monday), practice: authority == nil,
                      sky: hasWatch ? store.skySource(today: day) : nil, hasWatch: hasWatch)
    }

    func body(content: Content) -> some View {
        let current = inputs
        content
            .task(id: current) { await publish(current) }
            // A new day, or a Watch paired while away. Navigation: no haptic.
            .onChange(of: scenePhase, initial: true) { _, phase in
                if phase == .active { WatchGlanceSender.shared.activate() }
            }
    }

    private func publish(_ inputs: Inputs) async {
        let sender = WatchGlanceSender.shared
        guard inputs.hasWatch else { return }
        var snapshot = inputs.snapshot
        if let source = inputs.sky {
            let sky: PublicSky
            if let builtSky, builtSky.source == source {
                sky = builtSky.sky
            } else {
                sky = store.publicSky(today: source.today)
                builtSky = (source, sky)
            }
            snapshot.sky = GlanceSnapshot.SkyDays(sky)
        }
        let state = inputs.league
        guard inputs.practice, state.hasJoined, !state.rulesVersion.isScoreBased else {
            sender.send(snapshot)
            return
        }
        let week = state.week ?? LeagueWeek(containing: inputs.day)
        let league = state.league
        let version = state.rulesVersion
        let key = "\(week)-\(league.rawValue)-\(version.rawValue)"
        let build: Task<[LeagueRival], Never>
        if let rivals, rivals.key == key {
            build = rivals.task
        } else {
            // Streak and Photons don't wait for the rivals.
            if let last = sender.standing {
                snapshot.standing = last
                sender.send(snapshot)
            }
            build = Task.detached(priority: .utility) {
                LeagueField.group(players: [], rivals: LeagueField.rivals(week: week, league: league, version: version))
            }
            rivals = (key, build)
        }
        let field = await build.value
        guard !Task.isCancelled else { return }
        snapshot.standing = GlanceSnapshot.Standing(state: state, today: inputs.day, field: field,
                                                    ends: inputs.ends, practice: true)
        sender.send(snapshot)
    }
}
