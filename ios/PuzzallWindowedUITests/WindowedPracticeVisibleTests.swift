import XCTest

/// A clean disposable Mac account/container or visionOS simulator is required.
/// No save injection, launch overrides, forced clicks, or hidden test controls.
final class WindowedPracticeVisibleTests: XCTestCase {
    @MainActor
    func testVisiblePracticeNoteUndoAndRelaunch() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let play = app.buttons["public-solo-play"]
        XCTAssertTrue(play.waitForExistence(timeout: 15))
        try activate(play)
        let done = app.buttons["windowed-rules-done"]
        XCTAssertTrue(done.waitForExistence(timeout: 60))
        try activate(done)
        // Rules can be reopened from the title, not just on first encounter.
        try activate(app.buttons["windowed-rules"])
        XCTAssertTrue(done.waitForExistence(timeout: 10))
        try activate(done)
        let cells = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH %@", "number-grid-cell-"))
        XCTAssertTrue(cells.firstMatch.waitForExistence(timeout: 60))
        let empty = try XCTUnwrap(cells.allElementsBoundByIndex.first {
            $0.isHittable && $0.label.contains(", empty")
        })
        let id = empty.identifier
        let initialLabel = empty.label
        let initialBoard = cells.allElementsBoundByIndex.map { $0.label }
        try activate(empty)
        try activate(app.buttons["Notes"])
        let key = app.buttons["number-pad-1"]
        XCTAssertEqual(key.label, "Note 1")
        try activate(key)
        let cell = app.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(cell.isHittable && cell.label.contains(", notes 1"))
        try activate(app.buttons["Undo"])
        XCTAssertEqual(cell.label, initialLabel)
        try activate(cell)
        #if os(macOS)
        // Exercise the keyboard binding on the actual selected board, then
        // verify the identical visible cell changed, not a hidden test path.
        app.typeText("1")
        #else
        try activate(key)
        #endif
        XCTAssertTrue(cell.label.contains(", notes 1"))
        try activate(app.buttons["windowed-restart"])
        let confirm = app.buttons["Restart puzzle"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10))
        try activate(confirm)
        XCTAssertEqual(cells.allElementsBoundByIndex.map { $0.label }, initialBoard)
        try activate(cell)
        try activate(app.buttons["Notes"])
        try activate(key)
        XCTAssertTrue(cell.label.contains(", notes 1"))
        app.terminate()
        app.launch()
        let restored = app.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(restored.waitForExistence(timeout: 20) && restored.isHittable)
        XCTAssertFalse(done.exists, "Seen family does not auto-open on restore")
        XCTAssertTrue(restored.label.contains(", notes 1"))
        XCTAssertTrue(app.buttons["Choose puzzle"].exists)
        XCTAssertFalse(app.buttons["League"].exists)
        XCTAssertFalse(app.buttons["Shop"].exists)
        XCTAssertFalse(app.buttons["Sign in"].exists)
    }

    @MainActor
    private func activate(_ element: XCUIElement) throws {
        guard element.exists, element.isHittable, element.isEnabled else {
            XCTFail("Expected an enabled visible control: \(element.identifier)")
            throw NSError(domain: "WindowedPracticeVisibleTests", code: 1)
        }
        #if os(macOS)
        element.click()
        #else
        element.tap()
        #endif
    }
}
