import GameKit
import PuzzleCore
import SwiftUI

/// Where a Game Center activity (from Apple's Games app, a challenge or an invite) takes the player.
enum GameCenterDestination: Equatable {
    case today, league, friends
}

/// The app's one Game Center sign-in and friends list. Everything social goes through here, so
/// only one authentication handler is ever installed.
@MainActor
@Observable
final class GameCenter {
    static let shared = GameCenter()

    enum FriendsAccess: Equatable {
        case unknown, notAsked, allowed, refused, failed
    }

    private(set) var isSignedIn = false
    /// Observable generation, not a persisted or displayed identifier.
    private(set) var accountRevision: UInt64 = 0
    @ObservationIgnored private var friendsFence = SocialReadFence()
    static var actualAccount: String? {
        guard !isAutomatedRun else { return nil }
        let player = GKLocalPlayer.local
        return player.isAuthenticated && !player.gamePlayerID.isEmpty ? player.gamePlayerID : nil
    }
    static var accountScope: SocialAccountScope? {
        SocialAccountScope(identity: actualAccount, revision: shared.accountRevision)
    }

    static func isCurrent(_ scope: SocialAccountScope) -> Bool {
        scope.matches(identity: actualAccount, revision: shared.accountRevision)
    }
    private(set) var playerName = ""
    private(set) var friends: [GKPlayer] = []
    private(set) var friendsAccess = FriendsAccess.unknown
    /// Set when Apple's side asks for a screen; `RootView` opens it and clears it.
    var destination: GameCenterDestination?
    /// An accepted invitation to a live race, for the Friends screen to open.
    var invite: GKInvite?
    /// How many Friends screens are on show.
    var friendsScreens = 0
    /// Runs after each sign-in, to send what was earned while signed out.
    @ObservationIgnored var onSignIn: (@MainActor () -> Void)? {
        // The Watch may have signed in before any screen was up.
        didSet { if isSignedIn { onSignIn?() } }
    }
    /// Apple's sign-in sheet, kept until there is a screen to show it on.
    @ObservationIgnored private var signInScreen: UIViewController?
    @ObservationIgnored private var started = false
    @ObservationIgnored private let listener = GameCenterListener()
    @ObservationIgnored private let activityListener: (any GKLocalPlayerListener)? = {
        if #available(iOS 26.0, *) { return GameCenterActivityListener() }
        return nil
    }()

    private init() {}

    /// Tests and screenshot tours launch with fixed data; a sign-in sheet would cover them.
    static var isAutomatedRun: Bool {
        let process = ProcessInfo.processInfo
        if process.environment["XCTestConfigurationFilePath"] != nil { return true }
        return process.arguments.contains { $0 == "-today" || $0 == "-test-store" || $0.hasPrefix("-sample") }
    }

    /// Signs in to Game Center, quietly if the player already is. Safe to call again.
    func authenticate() {
        presentSignIn()
        // The canonical online host installs its own handler when it is switched on.
        guard !started, !CanonicalCloudRollout.isEnabled, !Self.isAutomatedRun else { return }
        started = true
        GKLocalPlayer.local.authenticateHandler = { controller, _ in
            Task { @MainActor in
                if let controller {
                    GameCenter.shared.syncReadIdentity()
                    GameCenter.shared.signInScreen = controller
                    GameCenter.shared.presentSignIn()
                } else {
                    GameCenter.shared.signInScreen = nil
                    GameCenter.shared.refresh()
                }
            }
        }
    }

    private func presentSignIn() {
        guard let screen = signInScreen, let top = Self.topViewController() else { return }
        signInScreen = nil
        top.present(screen, animated: true)
    }

    private func syncReadIdentity() {
        let key = Self.actualAccount
        if friendsFence.update(identity: key) {
            accountRevision &+= 1
            friends = []; friendsAccess = .unknown
            invite = nil; destination = nil
            TurnMatches.shared.resetForAccount(key)
        }
        isSignedIn = key != nil
        playerName = isSignedIn ? GKLocalPlayer.local.displayName : ""
    }

    private func refresh() {
        syncReadIdentity()
        GKLocalPlayer.local.unregisterAllListeners()
        guard isSignedIn else { return }
        GKLocalPlayer.local.register(listener)
        if let activityListener { GKLocalPlayer.local.register(activityListener) }
        onSignIn?()
        Task { await loadFriends(asking: false) }
    }

    /// Loads only the current account's permitted friends. A delayed callback
    /// from sign-out, account switch, denial or a superseded request is discarded.
    func loadFriends(asking: Bool) async {
        syncReadIdentity()
        guard let token = friendsFence.begin(identity: Self.actualAccount) else { return }
        guard let access = await friendsPermission() else {
            guard friendsFence.accepts(token, actualIdentity: Self.actualAccount) else { return }
            friends = []; friendsAccess = .failed
            return
        }
        guard friendsFence.accepts(token, actualIdentity: Self.actualAccount) else { return }
        friendsAccess = access
        guard access == .allowed || (access == .notAsked && asking) else {
            friends = []
            return
        }
        do {
            let loaded = try await GKLocalPlayer.local.loadFriends()
            guard friendsFence.accepts(token, actualIdentity: Self.actualAccount) else { return }
            friends = loaded.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
            friendsAccess = .allowed
        } catch {
            let permission = await friendsPermission()
            guard friendsFence.accepts(token, actualIdentity: Self.actualAccount) else { return }
            friends = []
            friendsAccess = permission == .refused ? .refused : .failed
        }
    }

    private func friendsPermission() async -> FriendsAccess? {
        guard let status = try? await GKLocalPlayer.local.loadFriendsAuthorizationStatus() else { return nil }
        switch status {
        case .authorized: return .allowed
        case .notDetermined: return .notAsked
        case .denied, .restricted: return .refused
        @unknown default: return nil
        }
    }

    func showAchievements() {
        GKAccessPoint.shared.trigger(state: .achievements) {}
    }

    static func topViewController() -> UIViewController? {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        var top = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}

/// Apple's callbacks. They arrive off the main actor, so each hops over with plain values.
final class GameCenterListener: NSObject, GKLocalPlayerListener {
    func player(_ player: GKPlayer, receivedTurnEventFor match: GKTurnBasedMatch, didBecomeActive: Bool) {
        let key = player.gamePlayerID
        Task { @MainActor in
            guard GameCenter.actualAccount == key else { return }
            if didBecomeActive { GameCenter.shared.destination = .friends }
            await TurnMatches.shared.refresh()
        }
    }

    func player(_ player: GKPlayer, matchEnded match: GKTurnBasedMatch) {
        let key = player.gamePlayerID
        Task { @MainActor in
            guard GameCenter.actualAccount == key else { return }
            await TurnMatches.shared.refresh()
        }
    }

    func player(_ player: GKPlayer, didAccept invite: GKInvite) {
        let key = player.gamePlayerID
        Task { @MainActor in
            guard GameCenter.actualAccount == key else { return }
            GameCenter.shared.invite = invite
            GameCenter.shared.destination = .friends
        }
    }
}

/// Game activities (iOS 26): a tap on one in Apple's Games app opens its screen here. A listener of
/// its own, because the whole conformance has to be limited to iOS 26 with its method.
@available(iOS 26.0, *)
final class GameCenterActivityListener: NSObject, GKLocalPlayerListener {
    func player(_ player: GKPlayer, wantsToPlay activity: GKGameActivity,
                completionHandler: @escaping @Sendable (Bool) -> Void) {
        let destination: GameCenterDestination
        switch activity.activityDefinition.identifier {
        case GameCenterCatalog.todayActivityID: destination = .today
        case GameCenterCatalog.leagueActivityID: destination = .league
        default:
            completionHandler(false)
            return
        }
        let key = player.gamePlayerID
        Task { @MainActor in
            guard GameCenter.actualAccount == key else { completionHandler(false); return }
            GameCenter.shared.destination = destination
            completionHandler(true)
        }
    }
}
