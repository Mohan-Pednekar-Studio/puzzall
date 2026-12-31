import XCTest
@testable import PuzzleCore

final class CertifiedCandidateSearchTests: XCTestCase {
    func testAProcedurallyGeneratedBoardCannotBeRelabelledIntoAHigherBand() {
        var calls = 0
        let rejected = CertifiedCandidateSearch.search(kind: .towerOfHanoi, requested: .expert, seed: 93, maximumCandidates: 3, width: 1) { seed in
            calls += 1
            return PuzzleGenerator.generate(kind: .towerOfHanoi, difficulty: .expert, seed: seed)
        }
        XCTAssertNil(rejected)
        XCTAssertEqual(calls, 3)
    }

    func testAcceptedSeedReplaysIdenticallyEvenAfterARejectedCandidate() {
        // Candidate seed 93 is deliberately unavailable in this test
        // provider; the retry is a real, independently generated puzzle.
        let provider: (UInt64) -> Puzzle? = {
            if $0 == 93 { return nil }
            return PuzzleGenerator.generate(kind: .towerOfHanoi, difficulty: .easy, seed: $0)
        }
        let result = CertifiedCandidateSearch.search(kind: .towerOfHanoi, requested: .easy, seed: 93, maximumCandidates: 3, candidate: provider)
        XCTAssertNotNil(result)
        guard let result else { return }
        XCTAssertNotEqual(result.reproductionSeed, 93)
        XCTAssertEqual(result.evidence.provisionalBand, .easy)
        XCTAssertEqual(Optional(result.board), provider(result.reproductionSeed))
        XCTAssertEqual(result, CertifiedCandidateSearch.search(kind: .towerOfHanoi, requested: .easy, seed: result.reproductionSeed, candidate: provider))
    }

    func testAssessingCandidatesSideBySideAcceptsTheSameBoardAsOneByOne() {
        // The first three seeds are unavailable, so the search has to batch.
        var skipped: Set<UInt64> = [93]
        for i in UInt64(1)...2 { skipped.insert(Seeds.combine(0x4345525449464945, 93, i)) }
        let unavailable = skipped
        let provider: (UInt64) -> Puzzle? = {
            unavailable.contains($0) ? nil : PuzzleGenerator.generate(kind: .towerOfHanoi, difficulty: .easy, seed: $0)
        }
        let alone = CertifiedCandidateSearch.search(kind: .towerOfHanoi, requested: .easy, seed: 93, width: 1, candidate: provider)
        XCTAssertNotNil(alone)
        for width in [2, 6, 32] {
            XCTAssertEqual(CertifiedCandidateSearch.search(kind: .towerOfHanoi, requested: .easy, seed: 93, width: width, candidate: provider), alone)
        }
    }
}
