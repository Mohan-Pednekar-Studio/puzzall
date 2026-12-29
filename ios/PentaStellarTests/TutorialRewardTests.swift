import Foundation
import PuzzleCore
import XCTest
@testable import PentaStellar

@MainActor
final class TutorialRewardTests: XCTestCase {
    private let instant = Date(timeIntervalSince1970: 1_800_000_000)

    private func proof(seed: UInt64) throws -> TutorialCompletionProof {
        var starter = TutorialPractice.initial(playerSeed: seed)
        XCTAssertTrue(starter.apply(.hint))
        XCTAssertTrue(starter.apply(.check))
        let cell = try XCTUnwrap(starter.session.puzzle.givens.firstIndex(where: { $0 == nil }))
        XCTAssertTrue(starter.apply(.set(cell: cell, value: starter.session.puzzle.solution[cell])))
        return try XCTUnwrap(starter.completionProof)
    }

    func testLocalRewardIsPersistedOnceAndSurvivesReset() throws {
        let suite = "tutorial-reward-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = ProgressStore(defaults: defaults)
        store.setClock { self.instant }
        store.playerSeed = 260
        store.editSave { $0.tokens = TokenBank(stored: 2, since: instant, purchased: 11, earned: 6) }
        let complete = try proof(seed: store.playerSeed)
        XCTAssertFalse(store.claimInitialTutorial(TutorialCompletionProof(actions: []), generation: store.saveGeneration))
        XCTAssertFalse(store.claimInitialTutorial(complete, generation: store.saveGeneration + 1))
        XCTAssertTrue(store.claimInitialTutorial(complete, generation: store.saveGeneration))
        XCTAssertEqual(store.tokensNow.stored, store.tokensNow.capacity)
        XCTAssertEqual(store.tokensNow.purchased, 11)
        XCTAssertEqual(store.tokensNow.earned, 6)
        XCTAssertTrue(store.initialTutorialClaimed)
        XCTAssertTrue(store.spendTokens(1))
        XCTAssertFalse(store.claimInitialTutorial(complete, generation: store.saveGeneration))
        store.resetAll()
        XCTAssertTrue(store.initialTutorialClaimed)
        XCTAssertFalse(store.claimInitialTutorial(complete, generation: store.saveGeneration))
        let reopened = ProgressStore(defaults: defaults)
        XCTAssertTrue(reopened.initialTutorialClaimed)
        XCTAssertFalse(reopened.claimInitialTutorial(complete, generation: reopened.saveGeneration))
    }

    func testCanonicalRewardUsesVerifiedTranscriptAndStableReceipt() throws {
        var save = SaveData()
        save.playerSeed = 260
        save.canonicalTimeZoneID = "Etc/UTC"
        save.tokens = TokenBank(stored: 2, since: instant, earned: 6)
        let bytes = try JSONEncoder().encode(save)
        let complete = try proof(seed: 260)
        XCTAssertThrowsError(try ProgressStore.reduceCanonicalProgress(snapshot: bytes,
            command: .completeInitialTutorial(TutorialCompletionProof(actions: [])), operationID: UUID(), trustedDate: instant))
        let result = try ProgressStore.reduceCanonicalProgress(snapshot: bytes,
            command: .completeInitialTutorial(complete), operationID: UUID(), trustedDate: instant)
        let updated = try JSONDecoder().decode(SaveData.self, from: result.snapshot)
        XCTAssertEqual(updated.initialTutorialClaimed, true)
        XCTAssertEqual(updated.tokens?.stored, updated.tokens?.capacity)
        XCTAssertEqual(updated.tokens?.earned, 6)
        XCTAssertTrue(result.events.contains("tutorial:initial-v1"))
        XCTAssertThrowsError(try ProgressStore.reduceCanonicalProgress(snapshot: result.snapshot,
            command: .completeInitialTutorial(complete), operationID: UUID(), trustedDate: instant,
            confirmedEvents: result.events))
    }
}
