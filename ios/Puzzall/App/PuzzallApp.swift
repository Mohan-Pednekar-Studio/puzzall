import AVFoundation
import Combine
import PuzzleCore
import SwiftUI

@main
struct PuzzallApp: App {
    @UIApplicationDelegateAdaptor(PuzzleReminderAppDelegate.self) private var reminderDelegate
    // The local snapshot is opened once on the main actor after mounting
    // the brand first frame. Do not fabricate cloud or purchase progress.
    @State private var store: ProgressStore?
    // A cold-launch Live Activity tap arrives before the saved game is loaded.
    // Keep only its opaque token until Root validates the exact current try.
    @State private var pendingLeagueActivityToken: String?
    @State private var purchases = Purchases.live()
    /// Dev mode (internal TestFlight builds only); inert everywhere else.
    @State private var dev = DevModeController()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if let store, CanonicalCloudRollout.isEnabled {
                    // This dormant host never mounts the legacy writable navigation tree.
                    CanonicalOnlineHost().environment(store)
                        .onAppear { LiveLeague.reconcile(nil, mayStart: false) }
                } else {
                    BrandLaunchHost(ready: store != nil, charting: { isChartingToday }, onFinished: {
                        guard let store else { return }
                        GameCenter.shared.onSignIn = { store.reportToFriends() }
                        GameCenter.shared.authenticate()
                    }) {
                        if let store {
                            localRoot(store)
                        }
                    }
                    .task { await openSaveOnce() }
                }
            }
            .onOpenURL { url in
                guard !CanonicalCloudRollout.isEnabled,
                      let token = LeagueActivityPresentation.token(from: url) else { return }
                pendingLeagueActivityToken = token
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard !CanonicalCloudRollout.isEnabled, let store else { return }
            GameMusic.shared.setActive(phase == .active)
            if phase == .active { GameSounds.shared.becameActive() }
            else { GameSounds.shared.stopAll(); store.flush() }
        }
    }

    /// Today's current level is still being built.
    @MainActor
    private var isChartingToday: Bool {
        guard let store else { return false }
        let day = store.currentGameDay
        return !store.calibratedTierReady(day, tier: store.currentDailyTier(day))
            && !store.calibratedDailyFailed.contains(day)
    }

    @MainActor
    private func localRoot(_ store: ProgressStore) -> some View {
        RootView(leagueActivityToken: $pendingLeagueActivityToken)
            .environment(store)
            .environment(purchases)
            .environment(dev)
            .task {
                await purchases.loadOwnership()
                if !store.walletReady { await store.settleLeague(today: DayKey(date: store.now())) }
                store.setTokenPlan(purchases.hasPlus ? .infinity : .standard)
                await purchases.recoverMockPhotons(in: store)
                await purchases.loadItems()
                await StoreRulesSource.refresh()
            }
            .onChange(of: purchases.updateCount) { _, _ in
                Task { await purchases.recoverMockPhotons(in: store) }
            }
            .onChange(of: purchases.hasPlus) { _, _ in
                if purchases.hasLoaded { store.setTokenPlan(purchases.hasPlus ? .infinity : .standard) }
            }
            .onChange(of: store.walletReady) { _, ready in
                if ready && purchases.hasLoaded {
                    Task { await purchases.recoverMockPhotons(in: store) }
                }
            }
            .onChange(of: store.saveGeneration) { _, _ in
                if purchases.hasLoaded {
                    store.setTokenPlan(purchases.hasPlus ? .infinity : .standard)
                    Task {
                        if !store.walletReady { await store.settleLeague(today: DayKey(date: store.now())) }
                        await purchases.recoverMockPhotons(in: store)
                    }
                }
            }
            .preferredColorScheme(.dark)
            // SharePlay can start a group solve from a call or a chat at any time.
            .task { GroupPlay.shared.listen() }
            .tint(Color(red: 0.69, green: 0.58, blue: 1.0))
            .onAppear { [store] in Haptics.shared.isEnabled = { store.settings.haptics } }
            .onAppear { [store] in GameSounds.shared.isEnabled = { store.settings.sounds } }
            .onChange(of: store.settings.sounds) { _, enabled in
                if !enabled { GameSounds.shared.stopAll() }
            }
            .onAppear {
                GameMusic.shared.preferences(enabled: store.settings.music, volume: store.settings.ambientVolume)
                GameMusic.shared.setActive(scenePhase == .active)
            }
            .onChange(of: store.settings.music) { _, _ in
                GameMusic.shared.preferences(enabled: store.settings.music, volume: store.settings.ambientVolume)
            }
            .onChange(of: store.settings.ambientVolume) { _, _ in
                GameMusic.shared.preferences(enabled: store.settings.music, volume: store.settings.ambientVolume)
            }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification).receive(on: RunLoop.main)) { note in
                guard let number = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(rawValue: number) else { return }
                GameSounds.shared.interruption(began: type == .began)
                let rawOptions = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                GameMusic.shared.interruption(began: type == .began,
                    shouldResume: AVAudioSession.InterruptionOptions(rawValue: rawOptions).contains(.shouldResume))
            }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification).receive(on: RunLoop.main)) { note in
                guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                      let reason = AVAudioSession.RouteChangeReason(rawValue: raw) else { return }
                if reason == .oldDeviceUnavailable {
                    GameSounds.shared.stopAll()
                    GameMusic.shared.routeLost()
                } else if reason == .newDeviceAvailable {
                    GameMusic.shared.routeConnected()
                }
            }
            .onAppear { dev.attach(store: store, purchases: purchases) }
            .onAppear { MacWindow.keepUsable() }
    }

    /// Starts charting with the save, so the splash and Today never wait on each other.
    @MainActor
    private func adopt(_ opened: ProgressStore) {
        if !CanonicalCloudRollout.isEnabled { opened.prepareCalibratedDay(opened.currentGameDay) }
        store = opened
    }

    @MainActor
    private func openSaveOnce() async {
        guard store == nil else { return }
        // Give the first mount a scheduling opportunity, not a timed dwell.
        await Task.yield()
        guard !Task.isCancelled, store == nil else { return }
        #if DEBUG && targetEnvironment(simulator)
        // A fresh, isolated ordinary-profile fixture for UI tests; unlike sample
        // saves this exercises normal admission, and cannot read/write a real save.
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-isolated-ui-test-profile"), args.indices.contains(index + 1),
           let id = UUID(uuidString: args[index + 1]),
           let isolated = UserDefaults(suiteName: "puzzall.ui-test.\(id.uuidString)") {
            adopt(ProgressStore(defaults: isolated))
            return
        }
        #endif
        adopt(ProgressStore())
    }
}
