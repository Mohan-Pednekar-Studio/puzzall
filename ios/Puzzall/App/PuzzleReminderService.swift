import Combine
import Foundation
import Observation
import PuzzallKit
import SwiftUI
import UIKit
import UserNotifications
import WatchConnectivity

enum PuzzleReminderAvailability {
    static var isEnabled: Bool {
        #if DEBUG || PUZZALL_DEV_MODE
        true
        #else
        PuzzleReminderReleasePolicy.publicEnabled
        #endif
    }
}

@MainActor
struct PuzzleReminderSnapshot: Hashable {
    var daily: PuzzleReminderOpportunity?
    var league: PuzzleReminderOpportunity?
    var scheduleEligible = false

    static func read(store: ProgressStore, purchases: Purchases, authority: CanonicalSoloAuthority?) -> Self {
        // Never notify from test saves, stale canonical state or unavailable ownership.
        guard PuzzleReminderAvailability.isEnabled, store.saveKey == ProgressStore.playerSaveKey,
              authority?.mayMutate ?? true else { return .init() }
        let day = store.currentGameDay
        let policy = purchases.policy(for: store)
        let open = Set(store.openDailyTiers(day))
        let skipped = store.dailyPreclearedTiers(day)
        let balance = store.tokensNow.stored
        let vouchers = store.freeAttemptsLeft(today: day)
        let slots = DailyChallenge.tiers.flatMap { tier in
            let completed = store.dailyCompleted(day, tier: tier)
            return store.dailyKinds(day, tier: tier).map { kind in
                let route = GameRoute.daily(kind, day, tier: tier)
                let saved = store.hasSavedDaily(kind, day: day, tier: tier)
                // Do not rerun the full route gate for unreachable or already resolved slots.
                guard !completed.contains(kind), !skipped.contains(tier), open.contains(tier) || saved else {
                    return PuzzleReminderPolicy.DailySlot(open: false, cleared: completed.contains(kind),
                        precleared: skipped.contains(tier), accessible: false, affordable: false, resumable: false,
                        family: kind, difficulty: tier)
                }
                let entry = GameAdmission.attempt(route, store: store)
                let cost = entry.map { policy.attemptCost($0.difficulty, retry: $0.retry) } ?? 0
                let voucher = vouchers > 0 && (tier == .hard || tier == .expert)
                return PuzzleReminderPolicy.DailySlot(open: open.contains(tier) || saved,
                    cleared: completed.contains(kind), precleared: skipped.contains(tier),
                    accessible: GameAdmission.access(route, store: store, policy: policy).isPlayable,
                    affordable: purchases.hasLoaded && (cost == 0 || (store.walletReady && (balance >= cost || voucher))),
                    resumable: saved, family: kind, difficulty: tier)
            }
        }
        // The streak is only worked out for a player who asked for the wrist tap.
        let streak = UserDefaults.standard.bool(forKey: PuzzleReminderService.tapKey) ? store.streak(today: day) : nil
        let daily = PuzzleReminderPolicy.daily(slots: slots, expiresAt: store.reminderDailyBoundary(day.offset(by: 1)),
                                               streakAwaitingTodayStar: streak.map { $0.current > 0 && !$0.todayDone } ?? false)
        let league = PuzzleReminderPolicy.league(ledger: store.league.weeklyLedger, entry: store.league.weeklyEntry,
            joined: store.league.hasJoined, rankedAvailable: authority?.weeklyLeagueConfigured == true,
            at: store.now())
        // Do not schedule real OS alerts from a synthetic test clock or a stale
        // server observation. The in-app indicators still use the real game state.
        return .init(daily: daily, league: league, scheduleEligible: abs(store.now().timeIntervalSinceNow) < 300)
    }
}

/// Device local only. No network, persistent player IDs, save mutation or permission
/// prompt on launch. A single worker serializes cancellation/replacement after state changes.
@MainActor @Observable
final class PuzzleReminderService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = PuzzleReminderService()
    static let enabledKey = "puzzall.reminders.enabled"
    static let minuteKey = "puzzall.reminders.minute"
    static let tapKey = "puzzall.reminders.tap"
    /// Silence on the phone when the custom file is bundled. The OS decides whether
    /// and where an alert sounds or taps; a Watch may use its own standard chime.
    private static let tapSound = "ReminderTap.wav"
    private static let reservedFireKey = "puzzall.reminders.reservedFire"
    private static let reservedLeagueFireKey = "puzzall.reminders.reservedLeagueFire"
    nonisolated private static let requestID = "puzzall.daily-league.reminder.v1"

    private(set) var authorization: UNAuthorizationStatus = .notDetermined
    /// Requested sound delivery is ineligible without OS sound permission.
    private(set) var soundAllowed = false
    var destination: PuzzleReminderPolicy.Destination?
    private var latest: PuzzleReminderSnapshot?
    private var workerRunning = false
    private let center = UNUserNotificationCenter.current()

    // Read live pairing/installation state rather than trusting a stale UI snapshot.
    private var watchAvailable: Bool {
        guard WatchGlanceSender.shared.hasWatch, WCSession.isSupported() else { return false }
        let session = WCSession.default
        return session.activationState == .activated && session.isPaired && session.isWatchAppInstalled
    }

    private var silentSoundAvailable: Bool {
        Bundle.main.url(forResource: "ReminderTap", withExtension: "wav") != nil
    }

    func refreshAuthorization() async {
        let settings = await center.notificationSettings()
        authorization = settings.authorizationStatus
        soundAllowed = settings.soundSetting == .enabled
    }

    /// Called only by the explicit Settings action.
    func requestPermission() async {
        await refreshAuthorization()
        if authorization == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert])
            await refreshAuthorization()
        }
    }

    /// Called only by the explicit wrist tap switch, for a permission granted without sound.
    func requestSound() async {
        await refreshAuthorization()
        let defaults = UserDefaults.standard
        guard PuzzleReminderAvailability.isEnabled, defaults.bool(forKey: Self.enabledKey),
              defaults.bool(forKey: Self.tapKey), watchAvailable, silentSoundAvailable,
              authorization != .denied, !soundAllowed else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        await refreshAuthorization()
    }

    func reconcile(_ snapshot: PuzzleReminderSnapshot) {
        latest = snapshot
        guard !workerRunning else { return }
        workerRunning = true
        Task { await drain() }
    }

    private func drain() async {
        defer { workerRunning = false }
        while let snapshot = latest {
            latest = nil
            await refreshAuthorization()
            // A newer state arrived during the OS read; only schedule the latest.
            if latest != nil { continue }
            let defaults = UserDefaults.standard
            let enabled = PuzzleReminderAvailability.isEnabled && snapshot.scheduleEligible && defaults.bool(forKey: Self.enabledKey)
            let stored = defaults.object(forKey: Self.minuteKey) as? Int ?? PuzzleReminderPolicy.defaultMinute
            let authorized = authorization == .authorized || authorization == .provisional || authorization == .ephemeral
            let now = Date.now
            let reserved = defaults.object(forKey: Self.reservedFireKey) as? Date
            let leagueReserved = defaults.object(forKey: Self.reservedLeagueFireKey) as? Date
            let plan = PuzzleReminderPolicy.plan(now: now, minute: stored, enabled: enabled, authorized: authorized,
                lastReservedFire: reserved, lastLeagueReservedFire: leagueReserved, daily: snapshot.daily, league: snapshot.league,
                tapWanted: defaults.bool(forKey: Self.tapKey), watchAvailable: watchAvailable,
                soundAllowed: authorization == .authorized && soundAllowed && silentSoundAvailable)
            let pending = await center.pendingNotificationRequests().first { $0.identifier == Self.requestID }
            if latest != nil { continue }
            if let plan {
                if let pending, reserved == plan.date,
                   pending.content.userInfo["destination"] as? String == plan.destination.rawValue,
                   pending.content.body == plan.message,
                   (pending.content.userInfo["tap"] as? Bool ?? false) == plan.taps,
                   pending.content.userInfo["progressKey"] as? String == "progress-v1:" + plan.visualKey { continue }
                // Adding the same identifier replaces the pending request atomically at
                // the notification service; avoid an asynchronous remove racing the add.
                let content = UNMutableNotificationContent()
                content.title = "Puzzall"
                content.body = plan.message
                content.userInfo = ["destination": plan.destination.rawValue, "progressKey": "progress-v1:" + plan.visualKey,
                                    "tap": plan.taps]
                // Do not request critical/time-sensitive interruption or bypass Focus.
                // No active interruption without explicit opt-in and known delivery prerequisites.
                content.interruptionLevel = plan.taps ? .active : .passive
                if plan.taps { content.sound = UNNotificationSound(named: UNNotificationSoundName(Self.tapSound)) }
                let artwork = PuzzleReminderArtwork.make(plan.progress)
                defer { if let artwork { try? FileManager.default.removeItem(at: artwork.file) } }
                if let artwork { content.attachments = [artwork.attachment] }
                let interval = plan.date.timeIntervalSinceNow
                guard interval > 0 else { continue }
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                do {
                    do {
                        try await center.add(.init(identifier: Self.requestID, content: content, trigger: trigger))
                    } catch {
                        // A rejected rich attachment must not suppress an otherwise
                        // authorized reminder. Replace the same request, never add another.
                        guard artwork != nil, latest == nil, plan.date > Date.now else { throw error }
                        content.attachments = []
                        let remaining = plan.date.timeIntervalSinceNow
                        guard remaining > 0 else { throw error }
                        try await center.add(.init(identifier: Self.requestID, content: content,
                                                   trigger: UNTimeIntervalNotificationTrigger(timeInterval: remaining, repeats: false)))
                    }
                    defaults.set(plan.date, forKey: Self.reservedFireKey)
                    if plan.destination == .league || plan.destination == .both {
                        defaults.set(plan.date, forKey: Self.reservedLeagueFireKey)
                    } else if leagueReserved.map({ $0 > now }) == true {
                        defaults.removeObject(forKey: Self.reservedLeagueFireKey)
                    }
                } catch {
                    // Do not leave an outdated earlier request after a failed replacement.
                    center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
                    if reserved.map({ $0 > now }) == true { defaults.removeObject(forKey: Self.reservedFireKey) }
                    if leagueReserved.map({ $0 > now }) == true { defaults.removeObject(forKey: Self.reservedLeagueFireKey) }
                }
            } else {
                center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
                // If a future reminder was cancelled before it could fire, it did not
                // consume the day. An expired reservation remains even if the alert was dismissed.
                if reserved.map({ $0 > now }) == true { defaults.removeObject(forKey: Self.reservedFireKey) }
                if leagueReserved.map({ $0 > now }) == true { defaults.removeObject(forKey: Self.reservedLeagueFireKey) }
            }
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.notification.request.identifier == Self.requestID,
              response.actionIdentifier == UNNotificationDefaultActionIdentifier,
              let raw = response.notification.request.content.userInfo["destination"] as? String,
              let target = PuzzleReminderPolicy.Destination(rawValue: raw) else { return }
        await MainActor.run { self.destination = target }
    }

    // No banner, sound or vibration during active play. The contextual page status
    // is enough inside the app, and the player can silence the OS reminder anytime.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [] }
}

@MainActor
final class PuzzleReminderAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = PuzzleReminderService.shared
        // A Watch message can launch the app with no screen, so it listens from the start.
        if !CanonicalCloudRollout.isEnabled { WatchGlanceSender.shared.activate() }
        return true
    }
}

struct PuzzleReminderSync: ViewModifier {
    let openLanding: (AppTab) -> Void
    @Environment(ProgressStore.self) private var store
    @Environment(Purchases.self) private var purchases
    @Environment(CanonicalSoloAuthority.self) private var authority: CanonicalSoloAuthority?
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(PuzzleReminderService.enabledKey) private var enabled = false
    @AppStorage(PuzzleReminderService.minuteKey) private var minute = PuzzleReminderPolicy.defaultMinute
    @AppStorage(PuzzleReminderService.tapKey) private var tap = false
    @State private var service = PuzzleReminderService.shared

    private var snapshot: PuzzleReminderSnapshot { .read(store: store, purchases: purchases, authority: authority) }
    func body(content: Content) -> some View {
        content
            .onChange(of: snapshot, initial: true) { _, value in
                // Canonical authority intentionally releases its writer on background.
                // That transition is not a solve or an opt-out; keep the already
                // scheduled known-day reminder until the next foreground reconciliation.
                if scenePhase == .active { service.reconcile(value) }
            }
            .onChange(of: enabled) { _, _ in service.reconcile(snapshot) }
            .onChange(of: minute) { _, _ in service.reconcile(snapshot) }
            .onChange(of: tap) { _, _ in service.reconcile(snapshot) }
            .onChange(of: service.authorization) { _, _ in
                if scenePhase == .active { service.reconcile(snapshot) }
            }
            .onChange(of: service.soundAllowed) { _, _ in
                if scenePhase == .active { service.reconcile(snapshot) }
            }
            .onChange(of: WatchGlanceSender.shared.hasWatch) { _, _ in
                if scenePhase == .active { service.reconcile(snapshot) }
            }
            .onChange(of: scenePhase) { _, phase in if phase == .active { service.reconcile(snapshot) } }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in service.reconcile(snapshot) }
            .onChange(of: service.destination, initial: true) { _, value in
                guard let value else { return }
                defer { service.destination = nil }
                guard PuzzleReminderAvailability.isEnabled, store.saveKey == ProgressStore.playerSaveKey else { return }
                // Recheck what remains rather than opening a stale puzzle or starting a clock.
                let current = snapshot, now = Date.now
                let daily = current.daily?.isActionable(at: now) == true
                let league = current.league?.isActionable(at: now) == true
                // A stale alert may still bring the player to the corresponding landing,
                // which displays actual current state, but can never start or debit a puzzle.
                if value == .league { openLanding(.league) }
                else if value == .today { openLanding(.today) }
                else { openLanding(!daily && league ? .league : .today) }
            }
    }
}
