import Foundation

/// Public-only target accepts exactly the reviewed shared release manifest.
/// An unfamiliar profile or enabled feature cannot silently mount the full app.
struct PublicReleaseProfile: Decodable {
    struct Public: Decodable {
        let profile: String
        let platforms: [String]
        let catalogue: String
        let enabled: [String]
        let disabled: [String]
    }
    struct Internal: Decodable {
        let profile: String
        let overrideIndependentSafetyGates: Bool
    }
    let schema: Int
    let game: String
    let publicRelease: Public
    let internalDev: Internal

    static let enabled: Set<String> = ["soloFreePlay", "calibratedDifficulty", "localProgress", "rules", "undo", "notes", "restart"]
    static let disabled: Set<String> = ["accounts", "nativeSync", "crossPlatformSync", "daily", "archive", "streaks", "worlds", "journey", "leaguePractice", "rankedCompetition", "multiplayer", "sharePlay", "friends", "liveActivities", "remoteNotifications", "achievements", "cosmetics", "guidedTutorials", "photons", "hints", "checks", "purchases", "subscriptions", "ads", "internalPuzzles"]
    var valid: Bool {
        schema == 1 && game == "puzzall" && publicRelease.profile == "solo-v1" &&
        publicRelease.catalogue == "releasedKindsV1" && Set(publicRelease.platforms) == Set(["ios", "android", "web"]) && publicRelease.platforms.count == 3 &&
        Set(publicRelease.enabled) == Self.enabled && publicRelease.enabled.count == Self.enabled.count &&
        Set(publicRelease.disabled) == Self.disabled && publicRelease.disabled.count == Self.disabled.count &&
        internalDev.profile == "full-existing-gates" && !internalDev.overrideIndependentSafetyGates
    }
    static func load(bundle: Bundle = .main) -> Self? {
        guard let url = bundle.url(forResource: "release-features", withExtension: "json"),
              let bytes = try? Data(contentsOf: url), bytes.count < 64_000,
              let profile = try? JSONDecoder().decode(Self.self, from: bytes), profile.valid else { return nil }
        return profile
    }
}
