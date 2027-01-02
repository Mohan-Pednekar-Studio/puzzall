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

    @MainActor
    func testSearchSelectsOnlyExplicitReleasedFamilyWithoutReplacingBoard() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let chooser = app.buttons["Choose puzzle"]
        let cells = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "number-grid-cell-"))
        // On a fresh install start the genuine default Sudoku. Otherwise the
        // preceding public test already left its real Sudoku board saved.
        if !cells.firstMatch.waitForExistence(timeout: 5) {
            let play = app.buttons["public-solo-play"]
            XCTAssertTrue(play.waitForExistence(timeout: 10))
            guard makeVisible(play, in: app, upwards: false), play.isEnabled else { XCTFail("Play is not visible"); return }
            play.tap()
        }
        XCTAssertTrue(cells.firstMatch.waitForExistence(timeout: 60))
        let empty = try XCTUnwrap(cells.allElementsBoundByIndex.first {
            $0.isHittable && $0.label.contains(", empty") && !$0.label.contains(", notes ")
        })
        let id = empty.identifier
        empty.tap()
        let notes = app.buttons["Notes"]
        guard makeVisible(notes, in: app, upwards: true), notes.isEnabled else { XCTFail("Notes is not visible"); return }
        notes.tap()
        let key = app.buttons["number-pad-1"]
        guard makeVisible(key, in: app, upwards: false), key.isEnabled else { XCTFail("Note key is not visible"); return }
        XCTAssertEqual(key.label, "Note 1")
        key.tap()
        let noted = app.descendants(matching: .any).matching(identifier: id).firstMatch
        guard makeVisible(noted, in: app, upwards: false) else { XCTFail("Edited cell is not visible"); return }
        XCTAssertTrue(noted.label.contains(", notes 1"))
        let savedLabel = noted.label
        guard makeVisible(chooser, in: app, upwards: false), chooser.isEnabled else { XCTFail("Choose puzzle is not visible"); return }
        chooser.tap()
        let search = app.textFields["public-solo-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 15) && search.isHittable)
        guard search.isHittable else { return }
        search.tap()
        search.typeText("MAZE")
        search.typeText("\n")
        let maze = app.buttons["public-solo-search-kind-maze"]
        XCTAssertTrue(maze.waitForExistence(timeout: 5) && maze.isHittable)
        XCTAssertFalse(app.buttons["public-solo-play"].exists, "Search never starts a puzzle")
        XCTAssertFalse(app.buttons["public-solo-search-kind-slidingTiles"].exists)
        let clear = app.buttons["public-solo-search-clear"]
        guard clear.isHittable else { XCTFail("Clear is not visible"); return }
        clear.tap()
        search.tap()
        search.typeText("sliding tiles")
        search.typeText("\n")
        XCTAssertTrue(app.staticTexts["public-solo-search-empty"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["public-solo-search-kind-slidingTiles"].exists)
        guard clear.isHittable else { XCTFail("Clear is not visible"); return }
        clear.tap()
        search.tap()
        search.typeText("maze")
        search.typeText("\n")
        guard maze.waitForExistence(timeout: 5), maze.isHittable else { XCTFail("Maze is not visible"); return }
        maze.tap()
        XCTAssertTrue(app.buttons["public-solo-play"].waitForExistence(timeout: 5))
        let resume = app.buttons["Return to puzzle"]
        XCTAssertTrue(resume.waitForExistence(timeout: 10), "The unfinished board must remain available")
        guard makeVisible(resume, in: app, upwards: true), resume.isEnabled else { XCTFail("Return is not visible"); return }
        resume.tap()
        let restored = app.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(restored.waitForExistence(timeout: 10))
        guard makeVisible(restored, in: app, upwards: false) else { XCTFail("Restored cell is not visible"); return }
        XCTAssertEqual(restored.label, savedLabel, "The exact visible edited Sudoku cell survived search and family selection")
        XCTAssertTrue(chooser.exists)
        XCTAssertFalse(app.textFields["public-solo-search"].exists)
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
