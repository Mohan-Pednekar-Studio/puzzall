import Foundation
import XCTest
@testable import PentaStellar

final class TurnRaceAccountScopeTests: XCTestCase {
    func testUnfinishedRunsAreScopedByOwnerTargetAndPurpose() throws {
        let a = TurnRaceSaveKey.make(owner: "player-a", target: "friend", kind: "challenge")
        let b = TurnRaceSaveKey.make(owner: "player-b", target: "friend", kind: "challenge")
        XCTAssertNotEqual(a, b)
        XCTAssertNotEqual(a, TurnRaceSaveKey.make(owner: "player-a", target: "friend-2", kind: "challenge"))
        XCTAssertNotEqual(a, TurnRaceSaveKey.make(owner: "player-a", target: "friend", kind: "reply"))
        XCTAssertEqual(a, TurnRaceSaveKey.make(owner: "player-a", target: "friend", kind: "challenge"))
        XCTAssertFalse(a.contains("player-a"))
        XCTAssertNotEqual(TurnRaceSaveKey.make(owner: "ab", target: "c", kind: "reply"),
                          TurnRaceSaveKey.make(owner: "a", target: "bc", kind: "reply"))
        let suite = "TurnRaceAccountScopeTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data([1]), forKey: a)
        XCTAssertNil(defaults.data(forKey: b))
        XCTAssertEqual(defaults.data(forKey: a), Data([1]))
    }

    func testLateDeliveryNeverClearsAReplacementRun() throws {
        let suite = "TurnRaceAccountScopeTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let key = TurnRaceSaveKey.make(owner: "a", target: "friend", kind: "challenge")
        let old = Data([1]), newer = Data([2])
        defaults.set(newer, forKey: key)
        TurnRaceSaveKey.removeIfUnchanged(key: key, expected: old, defaults: defaults)
        XCTAssertEqual(defaults.data(forKey: key), newer)
        TurnRaceSaveKey.removeIfUnchanged(key: key, expected: nil, defaults: defaults)
        XCTAssertEqual(defaults.data(forKey: key), newer)
        TurnRaceSaveKey.removeIfUnchanged(key: key, expected: newer, defaults: defaults)
        XCTAssertNil(defaults.data(forKey: key))
    }
}
