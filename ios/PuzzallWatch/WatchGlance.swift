import Observation
import PuzzallKit
import SwiftUI
import WatchConnectivity
import WatchKit
import WidgetKit

/// The last numbers the iPhone sent, kept for this app and its complications.
@MainActor
@Observable
final class WatchGlanceStore: NSObject, WCSessionDelegate {
    static let shared = WatchGlanceStore()
    private(set) var snapshot: GlanceSnapshot? = GlanceShare.read()

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        // The online practice client takes the delegate over and passes the context on.
        if session.delegate == nil { session.delegate = self }
        if session.activationState != .activated { session.activate() }
        else { receive(session.receivedApplicationContext[GlanceShare.contextKey] as? Data) }
    }

    func receive(_ data: Data?) {
        guard let data, let next = GlanceShare.decode(data) else { return }
        if next != snapshot { snapshot = next }
        // Compared with what's stored, so a write the keychain refused is tried again.
        if next != GlanceShare.read(), GlanceShare.write(next) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let data = session.receivedApplicationContext[GlanceShare.contextKey] as? Data
        Task { @MainActor in receive(data) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let data = applicationContext[GlanceShare.contextKey] as? Data
        Task { @MainActor in receive(data) }
    }
}

/// Lets a new context wake the app, so complications don't wait for it to be opened.
@MainActor
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() { WatchGlanceStore.shared.activate() }

    func applicationDidBecomeActive() { WatchGlanceStore.shared.activate() }

    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for task in backgroundTasks {
            guard task is WKWatchConnectivityRefreshBackgroundTask else {
                task.setTaskCompletedWithSnapshot(false)
                continue
            }
            WatchGlanceStore.shared.activate()
            Task { @MainActor in
                // Time for the pending context to reach the delegate.
                try? await Task.sleep(for: .seconds(2))
                WatchGlanceStore.shared.activate()
                task.setTaskCompletedWithSnapshot(false)
            }
        }
    }
}

/// The iPhone's streak, Photons and league place, under the Watch's puzzles. Read only.
struct WatchGlanceSection: View {
    var body: some View {
        if let snapshot = WatchGlanceStore.shared.snapshot {
            TimelineView(.everyMinute) { timeline in
                rows(snapshot, at: timeline.date)
            }
            if let sky = snapshot.sky?.sky {
                // Navigation: no haptic.
                NavigationLink { WatchSkyView(sky: sky) } label: {
                    Label("Your sky", systemImage: "sparkles").font(.caption2)
                        .frame(maxWidth: .infinity, minHeight: 28)
                }
                .accessibilityIdentifier("tiny-sky")
            }
        }
    }

    private func rows(_ snapshot: GlanceSnapshot, at now: Date) -> some View {
        let today = snapshot.today.today(on: DayKey(date: now))
        let bank = snapshot.photons.settled(at: now)
        return VStack(alignment: .leading, spacing: 4) {
            Text("On iPhone").font(.caption2).foregroundStyle(.secondary)
            Label(today.puzzles.isEmpty ? "\(today.streak)-day streak"
                  : "\(today.streak)-day streak · \(today.solved.count) of \(today.puzzles.count)",
                  systemImage: "flame.fill")
            Label {
                if let full = bank.fullRefill(at: now) {
                    Text("\(bank.stored) of \(bank.capacity) · full \(full, style: .time)")
                } else {
                    Text("\(bank.stored) Photons")
                }
            } icon: { Image(systemName: "sun.max.fill") }
            if let standing = snapshot.standing(at: now) {
                Label("\(standing.league.displayName)\(standing.place.map { " · \($0) of \(standing.size)" } ?? "")",
                      systemImage: "trophy.fill")
                Text("\(standing.practice ? "Practice · " : "")\(standing.line)")
                Text("Ends in \(standing.ends, style: .relative)")
            }
        }
        .font(.caption2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("tiny-glance")
    }
}
