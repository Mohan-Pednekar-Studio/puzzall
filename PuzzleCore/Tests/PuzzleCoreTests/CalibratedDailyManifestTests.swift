import XCTest
@testable import PuzzleCore

final class CalibratedDailyManifestTests: XCTestCase {
    func testStableDayScopedRecipeSeedsDoNotDependOnPlayerOrLegacyBoard() {
        let day = DayKey(year:2027,month:1,day:3)
        let seed = CalibratedDailyManifest.sourceSeed(kind:.sudoku,day:day,tier:.beginner)
        XCTAssertEqual(seed,CalibratedDailyManifest.sourceSeed(kind:.sudoku,day:day,tier:.beginner))
        XCTAssertNotEqual(seed,CalibratedDailyManifest.sourceSeed(kind:.sudoku,day:day,tier:.easy))
        XCTAssertNotEqual(seed,CalibratedDailyManifest.sourceSeed(kind:.sudoku,day:day.offset(by:1),tier:.beginner))
        XCTAssertNotEqual(seed,DailyChallenge.seed(for:.sudoku,day:day))
    }

    func testCosmicManifestCannotPublishWithAnInsufficientCertifiedProfile() {
        // Exact current provisional profile has too few independently
        // qualified Cosmic families for five distinct challenges. A
        // later, genuinely proven expansion may make this test obsolete.
        let count = PuzzleKind.releasedKindsV1.filter { CalibratedPuzzleGenerator.supports(.expert,for:$0) }.count
        if count < DailyChallenge.setSize {
            XCTAssertNil(CalibratedDailyManifest.produce(day:DayKey(year:2027,month:1,day:3),tier:.expert))
        }
        XCTAssertEqual(PuzzleGenerator.currentVersion,1)
    }
}
