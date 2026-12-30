import Foundation
import PuzzleCore
import XCTest
@testable import PentaStellar

final class LeagueActivityPresentationTests: XCTestCase {
    @MainActor
    func testLocalActiveAttemptResumeNeverDebitsOrStartsAnotherTry() async throws {
        let suite = "LeagueActivity-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = ProgressStore(defaults: defaults)
        store.setClock { Date() }
        let today = store.currentLeagueDay
        let attempt = try XCTUnwrap(store.nextLeagueAttempt(today: today))
        XCTAssertNil(LeagueActivityPresentation.read(store))
        XCTAssertTrue(store.startLeagueAttempt(attempt))
        let current = try XCTUnwrap(LeagueActivityPresentation.read(store))
        XCTAssertTrue(current.state.practice)
        let tries = store.league.triesLeft(today: today)
        let bank = store.tokensNow
        let model = GameModel(route: .league(attempt), store: store, requiredLeagueActivityToken: current.token)
        await model.load()
        XCTAssertFalse(model.leagueAwaitingStart)
        XCTAssertEqual(model.session?.leagueAttempt, attempt)
        XCTAssertTrue(model.clockRunning)
        model.startLeagueTry()
        XCTAssertEqual(store.league.triesLeft(today: today), tries)
        XCTAssertEqual(store.tokensNow.stored, bank.stored)
        XCTAssertEqual(store.league.openAttempt(today: today), attempt)
        model.stop()
        let next = try XCTUnwrap(store.nextLeagueAttempt(today: today))
        XCTAssertTrue(store.startLeagueAttempt(next))
        let new = try XCTUnwrap(LeagueActivityPresentation.read(store))
        XCTAssertNotEqual(current.token, new.token)
        let stale = GameModel(route: .league(attempt), store: store, requiredLeagueActivityToken: current.token)
        await stale.load()
        XCTAssertTrue(stale.attemptRejected)
        XCTAssertNil(stale.session)
        stale.startLeagueTry()
        XCTAssertEqual(store.league.openAttempt(today: today), next)
        stale.stop()
        store.switchSave(to: ProgressStore.devSaveKey)
        XCTAssertNil(LeagueActivityPresentation.read(store))
    }

    func testDeepLinkParserAcceptsOnlyOpaqueAttemptToken() throws {
        let token = String(repeating: "a1", count: 32)
        XCTAssertEqual(LeagueActivityPresentation.token(from: try XCTUnwrap(URL(string: "pentastellar://league-attempt/\(token)"))), token)
        for url in ["pentastellar://today/\(token)", "https://league-attempt/\(token)", "pentastellar://league-attempt/\(token)?start=1", "pentastellar://league-attempt/\(token)/extra", "pentastellar://league-attempt/short"] {
            XCTAssertNil(LeagueActivityPresentation.token(from: try XCTUnwrap(URL(string: url))))
        }
    }
}
