import XCTest
@testable import PentaStellar

final class SkySharingPreferencesTests: XCTestCase {
    func testAccountSpecificConsentAndRemovalSurviveSwitches() throws {
        let suite = "SkySharingPreferencesTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let a = SkySharingPreferences(defaults: defaults, account: "account-a")
        let b = SkySharingPreferences(defaults: defaults, account: "account-b")
        let sky = Data([1, 2, 3])
        XCTAssertFalse(a.isOn)
        XCTAssertFalse(b.isOn)
        a.consent(true)
        a.markSent(sky)
        XCTAssertTrue(a.hasSent(sky))
        XCTAssertFalse(b.hasSent(sky))
        a.consent(false)
        XCTAssertTrue(a.removalPending)
        b.consent(true)
        b.markSent(sky)
        XCTAssertTrue(a.removalPending)
        XCTAssertTrue(b.isOn)
        a.markRemoved()
        XCTAssertFalse(a.removalPending)
        XCTAssertTrue(b.hasSent(sky))
        XCTAssertTrue(b.isOn)
    }

    func testOnlyOriginalAccountAdoptsLegacyChoices() throws {
        let suite = "SkySharingMigrationTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("account-a", forKey: "pentastellar.share-sky")
        defaults.set("account-c", forKey: "pentastellar.share-sky.removal")
        let a = SkySharingPreferences(defaults: defaults, account: "account-a")
        let b = SkySharingPreferences(defaults: defaults, account: "account-b")
        let c = SkySharingPreferences(defaults: defaults, account: "account-c")
        b.adoptLegacy()
        XCTAssertFalse(b.isOn)
        XCTAssertEqual(defaults.string(forKey: "pentastellar.share-sky"), "account-a")
        a.adoptLegacy()
        XCTAssertTrue(a.isOn)
        XCTAssertNil(defaults.string(forKey: "pentastellar.share-sky"))
        XCTAssertEqual(defaults.string(forKey: "pentastellar.share-sky.removal"), "account-c")
        c.adoptLegacy()
        XCTAssertTrue(c.removalPending)
        XCTAssertFalse(c.isOn)
        XCTAssertNil(defaults.string(forKey: "pentastellar.share-sky.removal"))
        a.consent(false)
        a.adoptLegacy()
        XCTAssertFalse(a.isOn)
        XCTAssertTrue(a.removalPending)
    }
}
