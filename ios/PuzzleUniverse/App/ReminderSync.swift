import Combine
import PuzzleCore
import SwiftUI
import UIKit
import UserNotifications

/// Reconcile actual current-day availability when the game changes, on
/// foreground, significant-time changes and while a page stays open.
@MainActor
struct ReminderSync: ViewModifier {
    @Binding var tab: AppTab
    @Environment(ProgressStore.self) private var store
    @Environment(Purchases.self) private var purchases
    @Environment(CanonicalSoloAuthority.self) private var authority: CanonicalSoloAuthority?
    @Environment(\.scenePhase) private var scenePhase
    @State private var reminders = PuzzleReminders.shared

    private var snapshot: ReminderSnapshot {
        let day = store.currentGameDay
        let player = store.saveKey == ProgressStore.playerSaveKey && authority == nil
        let daily = player && !ReminderAvailability.dailyKinds(day: day, store: store, purchases: purchases).isEmpty
        // Current public/legacy League is local practice; it never schedules
        // ranked notifications. The dormant canonical path is not activated.
        return ReminderSnapshot(playerSave: player, day: day,
                                dailyDeadline: daily ? day.offset(by: 1).date() : nil,
                                leagueDeadline: nil)
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: snapshot, initial: true) { _, value in reminders.submit(value) }
            .onChange(of: scenePhase, initial: true) { _, _ in reminders.submit(snapshot) }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                reminders.submit(snapshot)
            }
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(60))
                    if !Task.isCancelled { reminders.submit(snapshot) }
                }
            }
            .onChange(of: reminders.destination, initial: true) { _, destination in
                guard let destination else { return }
                reminders.destination = nil
                guard snapshot.playerSave else { return }
                // A reminder tap only changes the destination. The existing
                // Continue/Resume control is the player's choice.
                tab = destination == .league ? .league : .today
            }
    }
}

@MainActor
struct ReminderSettingsSection: View {
    @State private var reminders = PuzzleReminders.shared

    private var preferredTime: Binding<Date> {
        Binding(get: {
            let minutes = reminders.preferredMinutes
            return Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60,
                                         second: 0, of: .now) ?? .now
        }, set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            reminders.chooseMinutes((components.hour ?? 18) * 60 + (components.minute ?? 30))
        })
    }

    var body: some View {
        Section {
            GamePreferenceSwitch("Puzzle reminders", isOn: Binding(get: { reminders.enabled },
                set: { reminders.chooseEnabled($0) }), identifier: "settings-puzzle-reminders")
                .disabled(reminders.requesting)
            DatePicker("Preferred time", selection: preferredTime, displayedComponents: .hourAndMinute)
                .accessibilityIdentifier("settings-reminder-time")
            if reminders.authorization == .denied {
                Text("Notifications are off in iOS Settings.").font(.caption).foregroundStyle(.secondary)
            }
        } header: {
            Text("Reminders")
        } footer: {
            Text("Optional, at most once a day (09:00–20:00). Local to this device; reopen after a time-zone change to refresh. League practice never sends ranked reminders.")
        }
    }
}
