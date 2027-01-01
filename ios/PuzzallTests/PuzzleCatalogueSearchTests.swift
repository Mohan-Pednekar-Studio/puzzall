import XCTest
import PuzzallKit
@testable import Puzzall

final class PuzzleCatalogueSearchTests: XCTestCase {
    func testCaseDiacriticsApostrophesAndWords() {
        XCTAssertTrue(PuzzleCatalogueSearch("  sudoku  ").matches(["Sudoku"]))
        XCTAssertTrue(PuzzleCatalogueSearch("SÚDOKU").matches(["Sudoku"]))
        XCTAssertTrue(PuzzleCatalogueSearch("ＳＵＤＯＫＵ").matches(["Sudoku"]))
        XCTAssertTrue(PuzzleCatalogueSearch("tour knights").matches(["Knight’s Tour"]))
        XCTAssertTrue(PuzzleCatalogueSearch("jig sud").matches(["Jigsaw Sudoku"]))
        XCTAssertTrue(PuzzleCatalogueSearch("named math").matches(["Cage Math", "Named puzzles"]))
        XCTAssertTrue(PuzzleCatalogueSearch("  ").isEmpty)
        XCTAssertTrue(PuzzleCatalogueSearch("---").isEmpty)
        XCTAssertTrue(PuzzleCatalogueSearch("").matches([]))
        XCTAssertFalse(PuzzleCatalogueSearch("maze").matches(["Sudoku"]))
        XCTAssertFalse(PuzzleCatalogueSearch("solar").matches(["Sudoku"]))
    }

    func testCallerSuppliedCatalogueNeverExpands() {
        let visible: [PuzzleKind] = [.latinSquare, .magicSquare, .sudoku]
        let selection = visible.filter { PuzzleCatalogueSearch("square").matches([$0.displayName]) }
        XCTAssertEqual(selection, [.latinSquare, .magicSquare])
        XCTAssertTrue(visible.filter { PuzzleCatalogueSearch("maze").matches([$0.displayName]) }.isEmpty)
        XCTAssertTrue(visible.filter { PuzzleCatalogueSearch("sliding tiles").matches([$0.displayName]) }.isEmpty)
        // Generic public player-facing names, not an unpublished brand alias or raw ID.
        XCTAssertFalse(PuzzleCatalogueSearch("takuzu").matches([PuzzleKind.takuzu.displayName(regionCode: "US")]))
        XCTAssertTrue(PuzzleCatalogueSearch("number place").matches([PuzzleKind.sudoku.displayName(regionCode: "JP")]))
        XCTAssertFalse(PuzzleCatalogueSearch("sudoku").matches([PuzzleKind.sudoku.displayName(regionCode: "JP")]))
        XCTAssertTrue(PuzzleCatalogueSearch("asia collection").matches(["The Lo Shu Turtle", "Asia", "Collections"]))
    }
}
