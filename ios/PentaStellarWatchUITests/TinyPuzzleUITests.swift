import XCTest

final class TinyPuzzleUITests: XCTestCase {
    func testTinyPuzzleTapUndoAndResumeWithoutScrolling() {
        let app = XCUIApplication()
        app.launch()
        let latin = app.buttons["Latin Square"]
        XCTAssertTrue(latin.waitForExistence(timeout: 12))
        XCTAssertTrue(app.navigationBars["PentaStellar"].exists || app.staticTexts["PentaStellar"].exists,
                      "The Watch uses the game brand as its title")
        XCTAssertFalse(app.staticTexts["Tiny puzzles"].exists)
        // The menu starts right under the title row, not halfway down an empty screen. Its first row is
        // Resume when an earlier test (or player) left a puzzle unfinished, so measure that row.
        let resumeRow = app.buttons["Resume"]
        let firstRow = resumeRow.exists ? resumeRow : latin
        XCTAssertLessThanOrEqual(firstRow.frame.minY / app.frame.height, 0.4, "first menu row \(firstRow.frame) in \(app.frame)")
        capture(app, named: "01-watch-menu")
        latin.tap()
        let startNew = app.buttons["Start new"]
        if startNew.waitForExistence(timeout: 2) { startNew.tap() }
        let cells = (0..<9).map { app.buttons["tiny-cell-\($0)"] }
        XCTAssertTrue(cells[0].waitForExistence(timeout: 10))
        assertBoardDominates(cells, in: app)
        capture(app, named: "02-tiny-latin-square")
        app.buttons["Puzzle rules"].tap()
        XCTAssertTrue(bar(app, "OK").waitForExistence(timeout: 5))
        assertRulesFit(app)
        capture(app, named: "06-latin-rules")
        bar(app, "OK").tap()
        guard let editable = cells.first(where: { $0.isEnabled && $0.isHittable && ($0.value as? String) == "Empty" }) else {
            XCTFail("No visible editable cell"); return
        }
        editable.tap()
        XCTAssertTrue((editable.value as? String)?.hasPrefix("1") == true)
        let undo = bar(app, "tiny-undo")
        XCTAssertEqual(undo.label, "Undo")
        undo.tap()
        XCTAssertEqual(undo.label, "Undo")
        XCTAssertEqual(editable.value as? String, "Empty")
        editable.tap()
        app.swipeLeft()
        XCTAssertEqual(undo.label, "Undo")
        XCTAssertEqual(editable.value as? String, "Empty", "Swipe left must undo without changing another cell")

        // The selected tile stays in place; rotating the physical Crown changes only that tile.
        let otherCells = cells.filter { $0.identifier != editable.identifier }
        let beforeCrown = otherCells.map { ($0.value as? String)?.components(separatedBy: ",").first }
        XCTAssertTrue(editable.isSelected, "Undo must keep the edited tile selected for Crown input")
        let framesBeforeCrown = cells.map(\.frame)
        // XCTest's delta is a fraction of a full physical rotation, not a
        // symbol index. Exercise small turns and then a longer turn if needed.
        // Wait for actual AX entry updates instead of immediately resampling.
        for delta in [CGFloat(0.1), 0.1, 0.1, 0.2, 0.35] where editable.value as? String == "Empty" {
            XCUIDevice.shared.rotateDigitalCrown(delta: delta)
            let changed = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "value != %@", "Empty"), object: editable)
            if XCTWaiter.wait(for: [changed], timeout: 2) == .completed { break }
        }
        let crownEntry = (editable.value as? String)?.components(separatedBy: ",").first
        XCTAssertTrue(["1", "2", "3"].contains(crownEntry ?? ""), "Crown must edit the selected tile")
        XCTAssertEqual(otherCells.map { ($0.value as? String)?.components(separatedBy: ",").first }, beforeCrown)
        XCTAssertEqual(cells.map(\.frame), framesBeforeCrown, "The Crown edits, it does not scroll the board")
        capture(app, named: "05-watch-crown-selection")
        for _ in 0..<20 where editable.value as? String != "Empty" {
            bar(app, "tiny-undo").tap()
        }
        XCTAssertEqual(editable.value as? String, "Empty")
        editable.tap()
        app.swipeRight()
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 5), "Swipe right must return to the menu")
        XCTAssertTrue(app.buttons["Resume"].isHittable)
        XCTAssertTrue(app.buttons["Latin Square"].isHittable)
        XCTAssertTrue(app.buttons["Binary Puzzle"].isHittable)
        capture(app, named: "04-watch-resume-menu")
        app.buttons["Resume"].tap()
        XCTAssertTrue((editable.value as? String)?.hasPrefix("1") == true)
        app.terminate()
        app.launch()
        app.buttons["Resume"].tap()
        XCTAssertTrue((editable.value as? String)?.hasPrefix("1") == true)
        bar(app, "Puzzle menu").tap()
        let binary = app.buttons["Binary Puzzle"]
        XCTAssertTrue(binary.waitForExistence(timeout: 10))
        binary.tap()
        XCTAssertTrue(startNew.waitForExistence(timeout: 5))
        capture(app, named: "07-replace-puzzle")
        startNew.tap()
        let binaryCells = (0..<16).map { app.buttons["tiny-cell-\($0)"] }
        XCTAssertTrue(binaryCells[15].waitForExistence(timeout: 10))
        assertBoardDominates(binaryCells, in: app)
        capture(app, named: "03-tiny-binary-puzzle")
        app.buttons["Puzzle rules"].tap()
        XCTAssertTrue(bar(app, "OK").waitForExistence(timeout: 5))
        assertRulesFit(app)
        capture(app, named: "08-binary-rules")
        bar(app, "OK").tap()

        bar(app, "Puzzle menu").tap()
        app.buttons["Latin Square"].tap()
        XCTAssertTrue(startNew.waitForExistence(timeout: 5))
        startNew.tap()
        let board = (0..<9).map { app.buttons["tiny-cell-\($0)"] }
        XCTAssertTrue(board[8].waitForExistence(timeout: 5))
        // Solve only from the visible given values, exactly as a player could.
        var grid = board.map { cell in
            Int((cell.value as? String)?.components(separatedBy: ",").first ?? "") ?? 0
        }
        XCTAssertTrue(solveLatin(&grid))
        for (index,cell) in board.enumerated() where cell.isEnabled {
            for _ in 0..<grid[index] { cell.tap() }
        }
        XCTAssertTrue(bar(app, "Next").waitForExistence(timeout: 8))
        capture(app, named: "09-solved")
    }

    /// Preserve a real local board through the fail-closed launch. The Debug
    /// argument can only lock the Watch, never enable a canonical build's practice.
    func testCanonicalLockHidesEveryWritableRouteAndPreservesLocalBoard() {
        let app = XCUIApplication()
        app.launch()
        let latin = app.buttons["Latin Square"]
        XCTAssertTrue(latin.waitForExistence(timeout: 12))
        latin.tap()
        let replace = app.buttons["Start new"]
        if replace.waitForExistence(timeout: 2) { replace.tap() }
        let cells = (0..<9).map { app.buttons["tiny-cell-\($0)"] }
        XCTAssertTrue(cells[8].waitForExistence(timeout: 10))
        guard let edited = cells.first(where: { $0.isEnabled && $0.isHittable && ($0.value as? String) == "Empty" }) else {
            XCTFail("No visible editable Latin Square cell")
            return
        }
        edited.tap()
        let identifier = edited.identifier
        let previous = edited.value as? String
        XCTAssertTrue(previous?.hasPrefix("1") == true)
        app.terminate()

        app.launchArguments = ["-canonical-watch-lock"]
        app.launch()
        let locked = app.staticTexts["tiny-online-locked"]
        XCTAssertTrue(locked.waitForExistence(timeout: 8))
        XCTAssertTrue(locked.isHittable)
        XCTAssertFalse(app.buttons["Resume"].exists)
        XCTAssertFalse(app.buttons["Latin Square"].exists)
        XCTAssertFalse(app.buttons["Binary Puzzle"].exists)
        XCTAssertFalse(app.buttons["Magic Square"].exists)
        XCTAssertFalse(app.buttons["Five Queens"].exists)
        XCTAssertFalse(app.buttons["tiny-undo"].exists)
        XCTAssertFalse(app.buttons[identifier].exists)
        app.swipeLeft()
        XCUIDevice.shared.rotateDigitalCrown(delta: 0.2)
        XCTAssertTrue(locked.exists)
        capture(app, named: "14-canonical-watch-locked")
        app.terminate()

        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 10))
        app.buttons["Resume"].tap()
        XCTAssertTrue(app.buttons[identifier].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons[identifier].value as? String, previous)
        XCTAssertEqual(bar(app, "tiny-undo").label, "Undo")
    }

    func testMagicSquareAndFiveQueensFitTheWatch() {
        let app = XCUIApplication()
        app.launch()
        for (title, count, firstSymbol) in [("Magic Square", 9, "1"), ("Five Queens", 25, "Queen")] {
            let open = app.buttons[title]
            XCTAssertTrue(open.waitForExistence(timeout: 12), title)
            for _ in 0..<4 where !open.isHittable { app.swipeUp() }
            open.tap()
            let startNew = app.buttons["Start new"]
            if startNew.waitForExistence(timeout: 2) { startNew.tap() }
            let cells = (0..<count).map { app.buttons["tiny-cell-\($0)"] }
            XCTAssertTrue(cells[count - 1].waitForExistence(timeout: 10), title)
            assertBoardDominates(cells, in: app)
            capture(app, named: title == "Magic Square" ? "10-magic-square" : "11-five-queens")
            guard let editable = cells.first(where: { $0.isEnabled && $0.isHittable && ($0.value as? String) == "Empty" }) else {
                XCTFail("No visible editable cell on \(title)"); return
            }
            editable.tap()
            XCTAssertTrue((editable.value as? String)?.hasPrefix(firstSymbol) == true, title)
            bar(app, "tiny-undo").tap()
            XCTAssertEqual(editable.value as? String, "Empty", title)
            app.buttons["Puzzle rules"].tap()
            XCTAssertTrue(bar(app, "OK").waitForExistence(timeout: 5), title)
            assertRulesFit(app)
            capture(app, named: title == "Magic Square" ? "12-magic-rules" : "13-queens-rules")
            bar(app, "OK").tap()
            XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 5), "Interruption must hide a started board")
            XCTAssertFalse(cells[0].exists)
            app.buttons["Resume"].tap()
            XCTAssertTrue(cells[0].waitForExistence(timeout: 5))
            XCTAssertEqual(bar(app, "tiny-undo").label, "Undo")
            bar(app, "Puzzle menu").tap()
        }
    }

    func testAddedCluePuzzlesUseVisibleIconButtonsAndRealBoardCells() {
        let app = XCUIApplication()
        app.launch()
        let cases: [(String, Int, String, String)] = [
            ("futoshiki", 9, "Empty", "1"), ("kropki", 16, "Empty", "1"),
            ("skyscrapers", 9, "Empty", "1"), ("nonogram", 16, "Empty", "Filled"),
            ("lightUp", 16, "Empty", "Bulb"), ("loneNumbers", 16, "Unmarked", "Shaded")
        ]
        for (type, count, blank, filled) in cases {
            let open = app.buttons["tiny-picker-\(type)"]
            // A lazy grid may not expose a puzzle until it scrolls on screen.
            // Navigate only through the visible picker, in either direction.
            for _ in 0..<8 where !open.exists || !open.isHittable { app.swipeUp() }
            for _ in 0..<8 where !open.exists || !open.isHittable { app.swipeDown() }
            XCTAssertTrue(open.exists && open.isHittable, type)
            open.tap()
            let replace = app.buttons["Start new"]
            if replace.waitForExistence(timeout: 2) { replace.tap() }
            let cells = (0..<count).map { app.buttons["tiny-cell-\($0)"] }
            XCTAssertTrue(cells[count - 1].waitForExistence(timeout: 15), type)
            XCTAssertTrue(cells.allSatisfy { $0.exists && app.frame.contains($0.frame) }, type)
            guard let editable = cells.first(where: { $0.isEnabled && $0.isHittable &&
                (($0.value as? String)?.contains(blank) == true) }) else {
                XCTFail("No actual visible editable cell on \(type)"); return
            }
            let before = editable.value as? String
            editable.tap()
            let edited = editable.value as? String
            XCTAssertNotEqual(edited, before, type)
            if filled == "1" { XCTAssertTrue(edited?.hasPrefix("1") == true, type) }
            else { XCTAssertTrue(edited?.contains(filled) == true, type) }
            bar(app, "tiny-undo").tap()
            XCTAssertEqual(editable.value as? String, before, type)
            bar(app, "Puzzle menu").tap()
        }
    }

    func testWatchCageAndRegionCluesAreAccessibleAndPlayable() {
        let app = XCUIApplication()
        app.launch()
        for (type, count, clue) in [("cageMath", 9, "Cage"), ("jigsawSudoku", 16, "Irregular region"), ("sumCages", 16, "Cage"), ("sudoku", 16, "Box")] {
            let open = app.buttons["tiny-picker-\(type)"]
            for _ in 0..<10 where !open.exists || !open.isHittable { app.swipeUp() }
            for _ in 0..<10 where !open.exists || !open.isHittable { app.swipeDown() }
            XCTAssertTrue(open.exists && open.isHittable, type)
            guard open.exists && open.isHittable else { return }
            open.tap()
            let replace = app.buttons["Start new"]
            if replace.waitForExistence(timeout: 2) { replace.tap() }
            let cells = (0..<count).map { app.buttons["tiny-cell-\($0)"] }
            XCTAssertTrue(cells[count - 1].waitForExistence(timeout: 15), type)
            XCTAssertTrue(cells.allSatisfy { $0.exists && app.frame.contains($0.frame) })
            guard let editable = cells.first(where: {
                $0.isEnabled && $0.isHittable && (($0.value as? String)?.contains("Empty") == true)
            }) else { XCTFail("No visible editable square on \(type)"); return }
            let before = editable.value as? String
            XCTAssertTrue(before?.contains(clue) == true, "The actual public clue must be present")
            editable.tap()
            XCTAssertTrue((editable.value as? String)?.hasPrefix("1") == true)
            bar(app, "tiny-undo").tap()
            XCTAssertEqual(editable.value as? String, before)
            bar(app, "Puzzle menu").tap()
        }
    }

    func testWatchMapColoursTheWholeVisibleRegion() throws {
        let app = XCUIApplication()
        app.launch()
        let open = app.buttons["tiny-picker-map"]
        for _ in 0..<10 where !open.exists || !open.isHittable { app.swipeUp() }
        for _ in 0..<10 where !open.exists || !open.isHittable { app.swipeDown() }
        XCTAssertTrue(open.exists && open.isHittable)
        open.tap()
        let replace = app.buttons["Start new"]
        if replace.waitForExistence(timeout: 2) { replace.tap() }
        let cells = (0..<25).map { app.buttons["tiny-cell-\($0)"] }
        XCTAssertTrue(cells.last!.waitForExistence(timeout: 15))
        let editable = try XCTUnwrap(cells.first { $0.isEnabled && $0.isHittable &&
            ($0.value as? String)?.contains("Empty") == true })
        let initial = try XCTUnwrap(editable.value as? String)
        let range = try XCTUnwrap(initial.range(of: ", Region "))
        let region = String(initial[range.lowerBound...])
        let regionCells = cells.filter { ($0.value as? String)?.hasSuffix(region) == true }
        XCTAssertFalse(regionCells.isEmpty)
        editable.tap()
        XCTAssertTrue(regionCells.allSatisfy { ($0.value as? String)?.hasPrefix("Pink circle") == true })
        let undo = bar(app, "tiny-undo")
        if undo.exists && undo.isEnabled {
            undo.tap()
            XCTAssertTrue(regionCells.allSatisfy { ($0.value as? String)?.hasPrefix("Empty") == true })
        } else {
            XCTAssertTrue(app.staticTexts["tiny-progress"].label.contains("Solved"))
        }
    }

    func testWatchMazeDrawsOnlyOnSwipeAndRemovesOnlyOnTap() throws {
        let app = XCUIApplication()
        app.launch()
        let open = app.buttons["tiny-picker-maze"]
        for _ in 0..<10 where !open.exists || !open.isHittable { app.swipeUp() }
        for _ in 0..<10 where !open.exists || !open.isHittable { app.swipeDown() }
        XCTAssertTrue(open.exists && open.isHittable)
        open.tap()
        let replace = app.buttons["Start new"]
        if replace.waitForExistence(timeout: 2) { replace.tap() }
        let cells = (0..<25).map { app.descendants(matching: .any)["tiny-maze-cell-\($0)"].firstMatch }
        XCTAssertTrue(cells.last!.waitForExistence(timeout: 15))
        // Every connected 5x5 maze has horizontal links. Exercise both
        // directions explicitly: parent navigation swipes must not steal them.
        let from = try XCTUnwrap(cells.indices.first { $0 % 5 < 4 && cells[$0].label.contains("east") })
        let to = from + 1
        let start = cells[from].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = cells[to].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let midpoint = start.withOffset(CGVector(dx: (cells[to].frame.midX - cells[from].frame.midX) / 2,
                                                 dy: (cells[to].frame.midY - cells[from].frame.midY) / 2))
        XCTAssertTrue(cells[from].label.contains("No drawn edges"))
        midpoint.tap() // An empty edge must do nothing.
        XCTAssertTrue(cells[from].label.contains("No drawn edges"))
        start.press(forDuration: 0.05, thenDragTo: end)
        XCTAssertTrue(cells[from].label.contains("Drawn east"))
        end.press(forDuration: 0.05, thenDragTo: start)
        XCTAssertTrue(cells[from].label.contains("Drawn east"), "reverse swipe is a no-op, not Undo")
        midpoint.tap()
        XCTAssertTrue(cells[from].label.contains("No drawn edges"))
        end.press(forDuration: 0.05, thenDragTo: start)
        XCTAssertTrue(cells[from].label.contains("Drawn east"), "leftward drawing remains on the board")
        XCTAssertTrue(cells[to].label.contains("Drawn west"))
        midpoint.tap()
        XCTAssertTrue(cells[from].label.contains("No drawn edges"))
    }

    func testWatchKnightUsesNextNumberAndLegalLandingOnly() throws {
        let app = XCUIApplication()
        app.launch()
        let open = app.buttons["tiny-picker-knight"]
        for _ in 0..<10 where !open.exists || !open.isHittable { app.swipeUp() }
        for _ in 0..<10 where !open.exists || !open.isHittable { app.swipeDown() }
        XCTAssertTrue(open.exists && open.isHittable)
        open.tap()
        let replace = app.buttons["Start new"]
        if replace.waitForExistence(timeout: 2) { replace.tap() }
        let cells = (0..<25).map { app.buttons["tiny-cell-\($0)"] }
        XCTAssertTrue(cells.last!.waitForExistence(timeout: 15))
        let next = app.staticTexts["tiny-progress"].label.replacingOccurrences(of: "Next: ", with: "")
        XCTAssertNotNil(Int(next))
        let landing = try XCTUnwrap(cells.first { $0.isEnabled && $0.isHittable &&
            ($0.value as? String)?.contains("legal knight landing") == true })
        landing.tap()
        XCTAssertTrue((landing.value as? String)?.hasPrefix(next) == true)
        let undo = bar(app, "tiny-undo")
        if undo.exists && undo.isEnabled {
            undo.tap()
            XCTAssertTrue((landing.value as? String)?.hasPrefix("Empty") == true)
            XCTAssertEqual(app.staticTexts["tiny-progress"].label, "Next: " + next)
        } else {
            XCTAssertTrue(app.staticTexts["tiny-progress"].label.contains("Solved"))
        }
    }

    func testWatchShapeFitPlacesWholePieceAndUndoesIt() throws {
        let app = XCUIApplication()
        app.launch()
        let open = app.buttons["tiny-picker-shape"]
        for _ in 0..<10 where !open.exists || !open.isHittable { app.swipeUp() }
        for _ in 0..<10 where !open.exists || !open.isHittable { app.swipeDown() }
        XCTAssertTrue(open.exists && open.isHittable)
        open.tap()
        let replace = app.buttons["Start new"]
        if replace.waitForExistence(timeout: 2) { replace.tap() }
        let cells = (0..<25).map { app.buttons["tiny-shape-cell-\($0)"] }
        XCTAssertTrue(cells.last!.waitForExistence(timeout: 15))
        app.buttons["tiny-shape-piece-1"].tap()
        let rotate = app.buttons["tiny-shape-rotate"]
        let flip = app.buttons["tiny-shape-flip"]
        XCTAssertTrue(rotate.exists && flip.exists)
        rotate.tap()
        flip.tap()
        func anchor() -> XCUIElement? {
            cells.first { $0.isEnabled && $0.isHittable &&
                ($0.value as? String)?.contains("legal anchor") == true }
        }
        for i in 0..<8 where anchor() == nil {
            if i == 4 { flip.tap() }
            rotate.tap()
        }
        let target = try XCTUnwrap(anchor())
        target.tap()
        XCTAssertTrue(app.buttons["tiny-shape-piece-1"].value as? String == "Placed")
        XCTAssertGreaterThan(cells.filter { ($0.value as? String)?.hasPrefix("Piece 1") == true }.count, 1)
        bar(app, "tiny-undo").tap()
        XCTAssertTrue(app.buttons["tiny-shape-piece-1"].value as? String == "Not placed")
        XCTAssertEqual(cells.filter { ($0.value as? String)?.hasPrefix("Piece 1") == true }.count, 0)
    }

    func testWatchMovePuzzleSelectionUndoAndResumeUsesVisibleControls() throws {
        let app = XCUIApplication()
        app.launch()
        func open(_ type: String) {
            let button = app.buttons["tiny-picker-\(type)"]
            for _ in 0..<5 where !button.isHittable { app.swipeDown() }
            for _ in 0..<10 where !button.isHittable { app.swipeUp() }
            XCTAssertTrue(button.exists && button.isHittable)
            button.tap()
            let replace = app.buttons["Start new"]
            if replace.waitForExistence(timeout: 3) { replace.tap() }
        }
        // A valid source and destination can be chosen from the actual visible
        // Hanoi stacks. The goal and disc sizes are all real player information.
        open("hanoi")
        let pegs = (0..<3).map { app.buttons["tiny-move-\($0)"] }
        XCTAssertTrue(pegs[2].waitForExistence(timeout: 12))
        func top(_ peg: XCUIElement) -> Int? {
            let text = peg.value as? String ?? ""
            guard let range = text.range(of: "Discs ") else { return nil }
            return Int(text[range.upperBound...].prefix(while: \.isNumber))
        }
        guard let source = pegs.indices.filter({ top(pegs[$0]) != nil }).min(by: {
            top(pegs[$0])! < top(pegs[$1])!
        }), let destination = pegs.indices.first(where: { $0 != source }) else {
            XCTFail("No visible top disc"); return
        }
        let before = pegs.map { $0.value as? String }
        pegs[source].tap()
        pegs[destination].tap()
        XCTAssertNotEqual(pegs.map { $0.value as? String }, before)
        bar(app, "tiny-undo").tap()
        XCTAssertEqual(pegs.map { $0.value as? String }, before)
        bar(app, "Puzzle menu").tap()
        app.buttons["Resume"].tap()
        XCTAssertEqual(pegs.map { $0.value as? String }, before)
        bar(app, "Puzzle menu").tap()

        // Sowing is one tap per genuine pit. The ring excludes the store and
        // off-board square, and an undo restores every changed seed count.
        open("sowing")
        let pits = [1,2,3,5,6,7,8].map { app.buttons["tiny-move-\($0)"] }
        XCTAssertTrue(pits.last!.waitForExistence(timeout: 12))
        let active = try XCTUnwrap(pits.first { (Int($0.value as? String ?? "") ?? 0) > 0 })
        let beforeSow = pits.map { $0.value as? String }
        active.tap()
        XCTAssertNotEqual(pits.map { $0.value as? String }, beforeSow)
        let undo = bar(app, "tiny-undo")
        if undo.exists && undo.isEnabled {
            undo.tap()
            XCTAssertEqual(pits.map { $0.value as? String }, beforeSow)
        } else {
            // A single move can finish a legitimately solvable start; the UI must say so.
            XCTAssertTrue(app.staticTexts["tiny-progress"].label.contains("Solved"))
        }
        capture(app, named: "watch-sowing-real-board")
    }

    /// watchOS can list a toolbar button more than once; use the copy on screen.
    private func bar(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", label, label))
        for index in 0..<matches.count where matches.element(boundBy: index).isHittable {
            return matches.element(boundBy: index)
        }
        return matches.firstMatch
    }

    private func solveLatin(_ grid: inout [Int]) -> Bool {
        guard let index = grid.firstIndex(of: 0) else { return true }
        let row = index / 3, column = index % 3
        for value in 1...3 where !(0..<3).contains(where: { grid[row * 3 + $0] == value || grid[$0 * 3 + column] == value }) {
            grid[index] = value
            if solveLatin(&grid) { return true }
            grid[index] = 0
        }
        return false
    }

    private func assertBoardDominates(_ cells: [XCUIElement], in app: XCUIApplication) {
        XCTAssertTrue(cells.allSatisfy { $0.exists && app.frame.contains($0.frame) })
        let board = cells.reduce(CGRect.null) { $0.union($1.frame) }
        XCTAssertGreaterThanOrEqual(board.width / app.frame.width, 0.75)
        XCTAssertGreaterThanOrEqual(board.height / app.frame.height, 0.55, "board \(board) in \(app.frame)")
        // Controls live in the row beside the clock, so the board starts just under it.
        XCTAssertLessThanOrEqual(board.minY / app.frame.height, 0.25, "board \(board) in \(app.frame)")
    }

    private func assertRulesFit(_ app: XCUIApplication) {
        for id in ["tiny-rules-description", "tiny-rules-edit", "tiny-rules-swipe"] {
            let element = app.descendants(matching: .any)[id]
            XCTAssertTrue(element.exists, id)
            XCTAssertTrue(app.frame.contains(element.frame), id + " must fit without scrolling")
        }
        XCTAssertTrue(bar(app, "OK").isHittable)
    }

    private func capture(_ app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
