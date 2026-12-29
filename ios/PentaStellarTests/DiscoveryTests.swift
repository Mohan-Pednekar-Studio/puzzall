import Foundation
import PuzzleCore
import XCTest
@testable import PentaStellar

@MainActor
final class DiscoveryTests: XCTestCase {
    private func makeStore(discovery: Bool = true) throws -> ProgressStore {
        let suite = "Discovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let store = ProgressStore(defaults: defaults)
        store.discoveryOverride = discovery
        return store
    }

    private func clear(_ store: ProgressStore, _ kinds: [PuzzleKind]) {
        store.editSave { save in
            for kind in kinds {
                save.stats[kind] = KindStats(started: 1, solved: 1, byDifficulty: [.beginner: DifficultyStats(solved: 1)])
            }
        }
    }

    private let free = AccessPolicy(entitlements: .none)
    private let infinity = AccessPolicy(entitlements: .init(hasPlus: true))

    func testUndiscoveredFamiliesAreLockedWhateverThePlayerOwns() throws {
        let store = try makeStore()
        for policy in [free, infinity] {
            XCTAssertEqual(GameAdmission.access(.new(.takuzu, .beginner), store: store, policy: policy),
                           .locked(.undiscovered(.takuzu)))
            XCTAssertEqual(GameAdmission.access(.new(.sudoku, .beginner), store: store, policy: policy), .free)
        }
        let open = try makeStore(discovery: false)
        XCTAssertEqual(GameAdmission.access(.new(.takuzu, .beginner), store: open, policy: free), .free)
    }

    func testAChartedPuzzleIsFreeAndSolvingItDiscoversTheFamilyForGood() throws {
        let store = try makeStore()
        let ref = store.discoveryRef(for: .takuzu)
        XCTAssertFalse(GameAdmission.access(.expedition(ref), store: store, policy: free).isPlayable)
        clear(store, [.sudoku, .maze, .queens])
        let route = GameRoute.expedition(ref)
        XCTAssertEqual(GameAdmission.access(route, store: store, policy: free), .free)
        let entry = try XCTUnwrap(GameAdmission.attempt(route, store: store))
        XCTAssertEqual(GameAdmission.cost(route, difficulty: entry.difficulty, retry: true, store: store, policy: free), 0)

        let level = try XCTUnwrap(Expedition.level(ref))
        var session = GameSession(puzzle: try XCTUnwrap(level.resolvedPuzzle()), packLevel: ref)
        store.recordStart(.takuzu)
        store.save(session)
        XCTAssertFalse(store.isDiscovered(.takuzu), "starting discovers nothing")
        XCTAssertTrue(session.solveForDev())
        store.recordSolve(session)
        XCTAssertTrue(store.isDiscovered(.takuzu))
        let marks = store.discoveryMarks
        store.recordSolve(session)
        XCTAssertEqual(store.discoveryMarks, marks, "a replay earns no mark")
        XCTAssertEqual(store.discoveredCount, OdysseyDiscovery.starters.count + 1)
        store.resetAll()
        XCTAssertTrue(store.isDiscovered(.takuzu))
    }

    func testAnEarlierOdysseySolveStillCountsAndSurvivesAReset() throws {
        let store = try makeStore()
        store.markPackLevelSolved(PackLevelRef(packID: Expedition.packID(for: .takuzu), index: 0))
        XCTAssertTrue(store.isDiscovered(.takuzu))
        store.resetAll()
        XCTAssertTrue(store.isDiscovered(.takuzu))
        XCTAssertFalse(store.isDiscovered(.futoshiki))
    }
}
