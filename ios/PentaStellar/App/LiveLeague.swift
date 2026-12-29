import ActivityKit
import Combine
import Foundation
import CryptoKit
import PuzzleCore
import SwiftUI
import UIKit

/// Native internal rollout only. The canonical online host is deliberately
/// excluded until trusted server-clock and cross-device lease tests pass.
struct LeagueActivityPresentation: Equatable {
    let token: String
    let league: League
    let attempt: LeagueAttempt
    let state: LeagueActivityAttributes.ContentState

    @MainActor
    static func read(_ store: ProgressStore, deviceDate: Date = Date()) -> Self? {
        #if PENTASTELLAR_DEV_MODE || DEBUG
        guard !CanonicalCloudRollout.isEnabled else { return nil }
        let now = store.now()
        // ActivityKit renders against the real system date. Never show a
        // plausible-looking timer for the Dev time-travel clock.
        guard abs(now.timeIntervalSince(deviceDate)) < 5 else { return nil }
        let today = store.currentLeagueDay
        guard let attempt = store.league.openAttempt(today: today) else { return nil }
        let deadline = store.leagueBoundary(attempt.scored?.weekly?.week.next.monday ?? attempt.day.offset(by: 1))
        guard let clock = LeagueActivityClock.read(league: store.league, today: today,
            at: now, expiresAt: deadline, session: store.savedSession(id: LeagueRound.puzzleID(for: attempt))) else { return nil }
        // Distinguish save/account/attempt and exact Start receipt without
        // including readable identity in the widget or deep-link URL.
        let key = "\(store.saveKey)|\(store.playerSeed)|\(attempt.canonicalIdentity)|\(clock.openedAt.timeIntervalSince1970.bitPattern)"
        let token = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        // Every currently admitted local League is practice, not provider rank.
        return Self(token: token, league: attempt.league ?? store.league.league, attempt: attempt,
                    state: .init(openedAt: clock.openedAt, expiresAt: clock.expiresAt,
                                 penaltySeconds: clock.penaltySeconds, practice: true))
        #else
        return nil
        #endif
    }

    static func token(from url: URL) -> String? {
        guard url.scheme == "pentastellar", url.host == "league-attempt", url.query == nil, url.fragment == nil,
              url.user == nil, url.password == nil, url.port == nil else { return nil }
        let parts = url.path.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0].isEmpty, parts[1].count == 64,
              parts[1].utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else { return nil }
        return String(parts[1])
    }
}

/// Serializes ActivityKit effects, so solve/expiry or a save change racing an
/// asynchronous update can't start a stale activity. No per-second app updates.
@MainActor
enum LiveLeague {
    private static var desired: LeagueActivityPresentation?
    private static var mayStart = false
    private static var revision = 0
    private static var worker: Task<Void, Never>?
    private static let requestedKey = "pentastellar.league-live-activity.requested"

    private static var requestedTokens: [String] {
        get { UserDefaults.standard.stringArray(forKey: requestedKey) ?? [] }
        set { UserDefaults.standard.set(Array(newValue.suffix(32)), forKey: requestedKey) }
    }

    static func reconcile(_ snapshot: LeagueActivityPresentation?, mayStart: Bool) {
        desired = snapshot
        self.mayStart = mayStart
        revision += 1
        guard worker == nil else { return }
        worker = Task { @MainActor in
            while true {
                let step = revision
                await synchronize(desired, mayStart: self.mayStart, revision: step)
                if step == revision { break }
            }
            worker = nil
        }
    }

    private static func synchronize(_ snapshot: LeagueActivityPresentation?, mayStart: Bool, revision step: Int) async {
        let allowed = ActivityAuthorizationInfo().areActivitiesEnabled
        let current = allowed ? snapshot : nil
        let activities = Activity<LeagueActivityAttributes>.activities
        let matching = activities.first { activity in
            activity.attributes.token == current?.token && activity.attributes.league == current?.league &&
                (activity.activityState == .active || activity.activityState == .stale)
        }
        for activity in activities where activity.id != matching?.id {
            let wasActive = activity.activityState == .active || activity.activityState == .stale
            await activity.end(nil, dismissalPolicy: .immediate)
            // An app-driven closure on save/attempt change is different from
            // the user dismissing the activity. Returning to a still-valid
            // other save's attempt may present it again.
            if allowed, activity.attributes.token != snapshot?.token,
               wasActive {
                requestedTokens = requestedTokens.filter { $0 != activity.attributes.token }
            }
        }
        guard step == revision else { return }
        guard let current, current.state.expiresAt > Date() else {
            if let matching { await matching.end(nil, dismissalPolicy: .immediate) }
            return
        }
        let content = ActivityContent(state: current.state, staleDate: current.state.expiresAt)
        if let matching {
            if matching.content.state != current.state || matching.content.staleDate != current.state.expiresAt {
                await matching.update(content)
            }
            return
        }
        // If iOS or the player dismissed the activity, don't resurrect it for
        // the same attempt (even after relaunch). Existing active ones reconcile.
        guard mayStart, !requestedTokens.contains(current.token) else { return }
        do {
            _ = try Activity.request(attributes: LeagueActivityAttributes(token: current.token, league: current.league),
                                     content: content, pushType: nil)
            requestedTokens = requestedTokens.filter { $0 != current.token } + [current.token]
        } catch {
            // Optional OS surface only; a request denial changes no game state.
        }
    }
}

/// Observe only changes to the admitted attempt / penalty, not wall-clock ticks.
/// Expiry shuts down while awake and is also the system stale date if suspended.
struct LeagueActivitySync: ViewModifier {
    @Environment(ProgressStore.self) private var store
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        let snapshot = LeagueActivityPresentation.read(store)
        content
            .onChange(of: snapshot, initial: true) { _, value in
                LiveLeague.reconcile(value, mayStart: phase == .active)
            }
            .onChange(of: store.clockRevision) { _, _ in
                LiveLeague.reconcile(LeagueActivityPresentation.read(store), mayStart: phase == .active)
            }
            .onChange(of: phase) { _, value in
                LiveLeague.reconcile(LeagueActivityPresentation.read(store), mayStart: value == .active)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                LiveLeague.reconcile(LeagueActivityPresentation.read(store), mayStart: phase == .active)
            }
            .task(id: snapshot?.state.expiresAt) {
                guard let deadline = snapshot?.state.expiresAt else { return }
                let delay = max(0, deadline.timeIntervalSinceNow)
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                guard !Task.isCancelled else { return }
                LiveLeague.reconcile(LeagueActivityPresentation.read(store), mayStart: phase == .active)
            }
    }
}
