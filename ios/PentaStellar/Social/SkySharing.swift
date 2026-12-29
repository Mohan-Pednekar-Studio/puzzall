import CloudKit
import CryptoKit
import Foundation
import GameKit
import PuzzleCore

/// Account-scoped sharing preferences. Legacy single-account choices are adopted only by
/// the exact account that originally made them; other accounts cannot erase those choices.
/// Persisted preference keys contain a hash, not a new raw Game Center identifier.
struct SkySharingPreferences {
    private static let onKey = "pentastellar.share-sky"
    private static let removalKey = "pentastellar.share-sky.removal"
    private static let sentKey = "pentastellar.share-sky.sent"
    let defaults: UserDefaults
    private let suffix: String
    private let account: String

    init(defaults: UserDefaults = .standard, account: String) {
        self.defaults = defaults
        self.account = account
        suffix = SHA256.hash(data: Data(account.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func key(_ base: String) -> String { base + "." + suffix }

    func adoptLegacy() {
        if defaults.string(forKey: Self.onKey) == account {
            if defaults.object(forKey: key(Self.onKey)) == nil {
                defaults.set(true, forKey: key(Self.onKey))
            }
            defaults.removeObject(forKey: Self.onKey)
        }
        if defaults.string(forKey: Self.removalKey) == account {
            if defaults.object(forKey: key(Self.removalKey)) == nil {
                defaults.set(true, forKey: key(Self.removalKey))
            }
            defaults.removeObject(forKey: Self.removalKey)
        }
    }

    var isOn: Bool { defaults.bool(forKey: key(Self.onKey)) }
    var removalPending: Bool { defaults.bool(forKey: key(Self.removalKey)) }

    func consent(_ on: Bool) {
        defaults.set(on, forKey: key(Self.onKey))
        defaults.set(!on, forKey: key(Self.removalKey))
        defaults.removeObject(forKey: key(Self.sentKey))
    }

    func hasSent(_ data: Data) -> Bool {
        defaults.data(forKey: key(Self.sentKey)) == Data(SHA256.hash(data: data))
    }

    func markSent(_ data: Data) {
        defaults.set(Data(SHA256.hash(data: data)), forKey: key(Self.sentKey))
    }

    func markRemoved() {
        defaults.set(false, forKey: key(Self.removalKey))
        defaults.removeObject(forKey: key(Self.sentKey))
    }
}

/// Existing opt-in public Sky sharing. Each request captures the exact Game Center identity
/// before any suspension and never targets a different player after an account change.
@MainActor
enum SkySharing {
    static let recordType = "PlayerSkyV1"
    private static let field = "sky"
    private static var tail: Task<Bool, Never>?

    private static var database: CKDatabase? {
        guard let id = Bundle.main.object(forInfoDictionaryKey: "PentaStellarCanonicalContainer") as? String,
              !id.isEmpty else { return nil }
        return CKContainer(identifier: id).publicCloudDatabase
    }

    static var isAvailable: Bool { database != nil }
    static var isOn: Bool {
        guard let scope = captureScope() else { return false }
        let preferences = SkySharingPreferences(account: scope.identity)
        preferences.adoptLegacy()
        return preferences.isOn
    }

    static func captureScope() -> SocialAccountScope? {
        guard let scope = GameCenter.accountScope,
              GKLocalPlayer.local.scopedIDsArePersistent() else { return nil }
        return scope
    }

    private static func current(_ scope: SocialAccountScope) -> Bool {
        GameCenter.isCurrent(scope) && GKLocalPlayer.local.scopedIDsArePersistent()
    }

    private static func recordID(_ account: String) -> CKRecord.ID {
        CKRecord.ID(recordName: "sky-" + account)
    }

    static func turnOn(_ sky: PublicSky, scope: SocialAccountScope) async -> Bool {
        guard current(scope) else { return false }
        let preferences = SkySharingPreferences(account: scope.identity)
        preferences.adoptLegacy()
        preferences.consent(true)
        return await enqueue(sky, scope: scope)
    }

    static func turnOff(scope: SocialAccountScope) async -> Bool {
        guard current(scope) else { return false }
        let preferences = SkySharingPreferences(account: scope.identity)
        preferences.adoptLegacy()
        preferences.consent(false)
        return await enqueue(nil, scope: scope)
    }

    @discardableResult
    static func publish(_ sky: PublicSky, scope: SocialAccountScope) async -> Bool {
        await enqueue(sky, scope: scope)
    }

    // Serializes the original API's writes so a pending off cannot overtake a save, or
    // delete a newer on. The most recent persisted consent determines the next operation.
    private static func enqueue(_ sky: PublicSky?, scope: SocialAccountScope) async -> Bool {
        guard current(scope) else { return false }
        let previous = tail
        let task = Task { @MainActor in
            _ = await previous?.value
            guard current(scope) else { return false }
            return await reconcile(sky, scope: scope)
        }
        tail = task
        return await task.value
    }

    private static func reconcile(_ sky: PublicSky?, scope: SocialAccountScope) async -> Bool {
        guard current(scope) else { return false }
        let preferences = SkySharingPreferences(account: scope.identity)
        preferences.adoptLegacy()
        guard let database else { return !preferences.isOn && !preferences.removalPending }
        let id = recordID(scope.identity)
        if !preferences.isOn {
            guard preferences.removalPending else { return true }
            do {
                _ = try await database.deleteRecord(withID: id)
            } catch let error as CKError where error.code == .unknownItem {
                // Already removed.
            } catch {
                return false
            }
            guard current(scope) else { return false }
            if !preferences.isOn { preferences.markRemoved() }
            return !preferences.isOn
        }
        // A later explicit on operation provides its own sky. An old off may not publish one.
        guard let sky else { return false }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(sky) else { return false }
        if preferences.hasSent(data) { return true }
        do {
            let record = (try? await database.record(for: id)) ?? CKRecord(recordType: recordType, recordID: id)
            guard current(scope), preferences.isOn else { return false }
            record[field] = data
            _ = try await database.save(record)
            guard current(scope), preferences.isOn else { return false }
            preferences.markSent(data)
            return true
        } catch {
            return false
        }
    }

    /// Another player's shared sky, or nil if they haven't shared one.
    static func sky(of other: GKPlayer) async throws -> PublicSky? {
        guard let database else { return nil }
        let id = recordID(other.gamePlayerID)
        do {
            let record = try await database.record(for: id)
            return (record[field] as? Data).flatMap(PublicSky.init(shared:))
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }
}
