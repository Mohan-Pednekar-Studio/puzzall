import Foundation
import Observation
import PuzzleCore
import SwiftUI
import UIKit
import UserNotifications

/// A device-local preference and one reserved reminder. No account, remote
/// notification service, analytics, purchase, reward or game mutation.
@MainActor
@Observable
final class PuzzleReminders: NSObject, UNUserNotificationCenterDelegate {
    static let shared = PuzzleReminders()
    static let requestID = "logiverse.puzzles.reminder.v1"
    private static let enabledKey = "logiverse.reminders.enabled.v1"
    private static let minutesKey = "logiverse.reminders.minutes.v1"
    private static let ledgerKey = "logiverse.reminders.ledger.v1"

    private(set) var enabled: Bool
    private(set) var preferredMinutes: Int
    private(set) var authorization: UNAuthorizationStatus = .notDetermined
    private(set) var requesting = false
    var destination: PuzzleReminderRoute?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let center: UNUserNotificationCenter
    @ObservationIgnored private var ledger: PuzzleReminderLedger
    @ObservationIgnored private var pendingInput: ReminderSnapshot?
    @ObservationIgnored private var lastInput: ReminderSnapshot?
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var intent = 0

    private init(defaults: UserDefaults = .standard, center: UNUserNotificationCenter = .current()) {
        self.defaults = defaults
        self.center = center
        enabled = defaults.bool(forKey: Self.enabledKey)
        preferredMinutes = PuzzleReminderPolicy.clampMinutes(
            defaults.object(forKey: Self.minutesKey) as? Int ?? PuzzleReminderPolicy.defaultMinutes)
        if let bytes = defaults.data(forKey: Self.ledgerKey) {
            if let saved = try? JSONDecoder().decode(PuzzleReminderLedger.self, from: bytes) { ledger = saved }
            else {
                // An unreadable ledger is not permission to repeat today's reminder.
                ledger = PuzzleReminderLedger(lastAttemptedDay: PuzzleReminderPolicy.localDay(at: .now, timeZone: .current))
            }
        } else { ledger = PuzzleReminderLedger() }
        super.init()
    }

    func installDelegate() { center.delegate = self }

    private static func permitted(_ status: UNAuthorizationStatus) -> Bool {
        status == .authorized || status == .provisional || status == .ephemeral
    }

    /// Only the user's visible Settings switch can request OS permission.
    func chooseEnabled(_ value: Bool) {
        intent += 1
        let ticket = intent
        if !value {
            requesting = false
            setEnabled(false)
            cancelOwnRequest(now: .now)
            if let lastInput { submit(lastInput) }
            return
        }
        requesting = true
        Task {
            let status = await center.notificationSettings().authorizationStatus
            var permitted = Self.permitted(status)
            if status == .notDetermined {
                permitted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            }
            let confirmed = await center.notificationSettings().authorizationStatus
            guard ticket == intent else { return }
            authorization = confirmed
            requesting = false
            setEnabled(permitted && Self.permitted(confirmed))
            if let lastInput { submit(lastInput) }
        }
    }

    func chooseMinutes(_ minutes: Int) {
        preferredMinutes = PuzzleReminderPolicy.clampMinutes(minutes)
        defaults.set(preferredMinutes, forKey: Self.minutesKey)
        if let lastInput { submit(lastInput) }
    }

    private func setEnabled(_ value: Bool) {
        enabled = value
        defaults.set(value, forKey: Self.enabledKey)
    }

    private func persistLedger() {
        if let bytes = try? JSONEncoder().encode(ledger) { defaults.set(bytes, forKey: Self.ledgerKey) }
    }

    private func cancelOwnRequest(now: Date) {
        ledger.advance(now: now)
        ledger.reserve(nil)
        persistLedger()
        center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
    }

    /// Serialize OS operations even when multiple scene/solve/permission changes
    /// arrive while the asynchronous notification center is answering.
    func submit(_ input: ReminderSnapshot) {
        lastInput = input
        pendingInput = input
        guard work == nil else { return }
        work = Task {
            while let next = pendingInput {
                pendingInput = nil
                await reconcile(next)
            }
            work = nil
        }
    }

    private func reconcile(_ input: ReminderSnapshot) async {
        let status = await center.notificationSettings().authorizationStatus
        guard pendingInput == nil else { return }
        authorization = status
        let allowed = Self.permitted(status)
        if enabled && !allowed && !requesting { setEnabled(false) }
        let now = Date.now, zone = TimeZone.current
        ledger.advance(now: now)
        persistLedger()
        guard input.day == PuzzleReminderPolicy.localDay(at: now, timeZone: zone),
              let plan = PuzzleReminderPolicy.plan(now: now, timeZone: zone,
                preferredMinutes: preferredMinutes, enabled: enabled && input.playerSave,
                authorized: allowed, dailyEligible: input.dailyDeadline != nil, dailyDeadline: input.dailyDeadline,
                leagueEligible: input.leagueDeadline != nil, leagueDeadline: input.leagueDeadline,
                lastAttemptedDay: ledger.lastAttemptedDay) else {
            cancelOwnRequest(now: now)
            return
        }
        let existing = await center.pendingNotificationRequests()
        guard pendingInput == nil, enabled else { return }
        if ledger.pending == plan, existing.contains(where: { request in
            request.identifier == Self.requestID &&
            (request.content.userInfo["day"] as? String) == plan.day.description &&
            (request.content.userInfo["route"] as? String) == plan.route.rawValue &&
            (request.content.userInfo["fire"] as? Double) == plan.fireDate.timeIntervalSince1970
        }) { return }
        // Recheck actual time after the OS await; a reached slot never catches up.
        guard plan.fireDate > .now else { cancelOwnRequest(now: .now); return }
        center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
        ledger.reserve(plan)
        persistLedger()
        let content = UNMutableNotificationContent()
        content.title = "Logiverse"
        switch plan.route {
        case .today: content.body = "Today's puzzles are ready when you are."
        case .league: content.body = "A League puzzle is ready when you are."
        case .both: content.body = "Today's puzzles and League are ready when you are."
        }
        content.sound = .default
        content.userInfo = ["day": plan.day.description, "route": plan.route.rawValue, "fire": plan.fireDate.timeIntervalSince1970]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, plan.fireDate.timeIntervalSinceNow), repeats: false)
        // If the app is killed or the OS refuses a request, the durable reservation
        // still prevents catching up a missed slot; a future slot can be retried.
        try? await center.add(UNNotificationRequest(identifier: Self.requestID, content: content, trigger: trigger))
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // While playing, the in-game markers are enough. No banner interruption.
        completionHandler(notification.request.identifier == "logiverse.puzzles.reminder.v1" ? [] : [.banner, .list])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let request = response.notification.request
        if request.identifier == "logiverse.puzzles.reminder.v1",
           response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           let raw = request.content.userInfo["route"] as? String, let route = PuzzleReminderRoute(rawValue: raw) {
            // Landing only. Even a delayed OS notification never opens a board.
            Task { @MainActor in PuzzleReminders.shared.destination = route }
        }
        completionHandler()
    }
}

/// Snapshot of actual content eligibility, not a countdown or saved mutation.
struct ReminderSnapshot: Equatable {
    let playerSave: Bool
    let day: DayKey
    let dailyDeadline: Date?
    let leagueDeadline: Date?
}

@MainActor
final class ReminderAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        PuzzleReminders.shared.installDelegate()
        return true
    }
}
