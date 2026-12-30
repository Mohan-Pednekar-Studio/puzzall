import XCTest

/// Run the isolated public scheme on a clean, disposable simulator. No setup
/// launch flags, seeded save/board, invisible controls or direct engine calls.
final class PublicSoloVisibleTests: XCTestCase {
    @MainActor
    func testFreshSoloNotesUndoAndRelaunchFromRealSavedBoard() throws {
        let app = XCUIApplication()
        app.launch()
        let play = app.buttons["public-solo-play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        guard play.isHittable else { XCTFail("Play is not visible"); return }
        play.tap() // The actual unseeded default Sudoku at its initial calibrated tier.
        let cells = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "number-grid-cell-"))
        XCTAssertTrue(cells.firstMatch.waitForExistence(timeout: 60))
        let empty = try XCTUnwrap(cells.allElementsBoundByIndex.first { $0.isHittable && $0.label.contains(", empty") })
        let id = empty.identifier, initialLabel = empty.label
        empty.tap()
        let notes = app.buttons["Notes"]
        guard makeVisible(notes, in: app, upwards: true) else { XCTFail("Expected visible control"); return }; notes.tap()
        let key = app.buttons["number-pad-1"]
        guard makeVisible(key, in: app, upwards: false) else { XCTFail("Expected visible control"); return }; XCTAssertEqual(key.label, "Note 1"); key.tap()
        let undo = app.buttons["Undo"]
        guard makeVisible(undo, in: app, upwards: true) else { XCTFail("Expected visible control"); return }; guard undo.isEnabled else { XCTFail("Undo is disabled"); return }
        let noted = app.descendants(matching: .any).matching(identifier: id).firstMatch
        guard makeVisible(noted, in: app, upwards: false) else { XCTFail("Expected visible control"); return }; XCTAssertTrue(noted.label.contains(", notes 1"))
        guard makeVisible(undo, in: app, upwards: true) else { XCTFail("Expected visible control"); return }; undo.tap()
        guard makeVisible(noted, in: app, upwards: false) else { XCTFail("Expected visible control"); return }; XCTAssertEqual(noted.label, initialLabel)
        // Persist a real visible note; a cold launch must restore the same board.
        noted.tap()
        guard makeVisible(key, in: app, upwards: true) else { XCTFail("Expected visible control"); return }; key.tap()
        app.terminate(); app.launch()
        let restored = app.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(restored.waitForExistence(timeout: 30))
        guard makeVisible(restored, in: app, upwards: false) else { XCTFail("Expected visible control"); return }; XCTAssertTrue(restored.label.contains(", notes 1"))
        XCTAssertTrue(app.buttons["Choose puzzle"].exists)
        XCTAssertFalse(app.buttons["League"].exists)
        XCTAssertFalse(app.buttons["Shop"].exists)
        XCTAssertFalse(app.buttons["Sign in"].exists)
    }

    /// Only ordinary player scrolling. Refuse to act until the control is visible.
    @MainActor private func makeVisible(_ element: XCUIElement, in app: XCUIApplication, upwards: Bool) -> Bool {
        for _ in 0..<4 {
            if element.exists && element.isHittable { return true }
            if upwards { app.swipeUp() } else { app.swipeDown() }
        }
        return element.exists && element.isHittable
    }
}
