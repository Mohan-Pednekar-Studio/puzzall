import XCTest

final class TutorialUITests: XCTestCase {
    @MainActor
    func testStarterUsesVisibleBoardAndFreeHelpThenFillsRealCore() throws {
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-sample-dailies", "0", "-sample-photon-one", "-test-store", "-reset-test-store"]
        app.launch()
        app.waitForGameLanding()
        let wallet = app.photonBalance()
        XCTAssertTrue(wallet.waitForExistence(timeout: 20))
        XCTAssertTrue(wallet.label.contains("1 of 10"))
        let open = app.buttons["today-guided-tutorial"]
        XCTAssertTrue(open.waitForExistence(timeout: 10) && open.isHittable)
        open.tap()
        let bank = app.descendants(matching: .any)["tutorial-practice-photons"]
        XCTAssertTrue(bank.waitForExistence(timeout: 10))
        XCTAssertTrue(bank.label.contains("2 free tutorial"))
        let hint = app.buttons["tutorial-hint"]
        XCTAssertTrue(hint.waitForExistence(timeout: 10) && hint.isHittable)
        hint.tap()
        XCTAssertTrue(bank.label.contains("1 free tutorial"))
        hint.tap() // the second stage of the same Hint is free
        XCTAssertTrue(bank.label.contains("1 free tutorial"))
        let cells = app.descendants(matching: .any)
        XCTAssertTrue(cells["number-grid-cell-0"].waitForExistence(timeout: 15))
        // Read only the board's player-facing VoiceOver labels, not a fixture or solution API.
        var values: [Int] = []
        for i in 0..<100 {
            let cell = cells["number-grid-cell-\(i)"]
            if !cell.exists { break }
            let fields = cell.label.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count >= 3 else { XCTFail("No visible clue at \(i)"); return }
            values.append(Int(fields[2]) ?? 0)
        }
        let n = Int(Double(values.count).squareRoot())
        XCTAssertEqual(n*n, values.count)
        guard let empty = values.firstIndex(of: 0) else { XCTFail("Expected a practice gap"); return }
        var solution = values
        func fill() -> Bool {
            guard let i = solution.firstIndex(of: 0) else { return true }
            let rowStart = (i / n) * n
            let column = i % n
            var used = Set<Int>()
            for offset in 0..<n {
                let rowIndex = rowStart + offset
                let columnIndex = offset * n + column
                used.insert(solution[rowIndex])
                used.insert(solution[columnIndex])
            }
            for number in 1...n where !used.contains(number) {
                solution[i] = number
                if fill() { return true }
            }
            solution[i] = 0
            return false
        }
        XCTAssertTrue(fill())
        let cell = cells["number-grid-cell-\(empty)"]
        XCTAssertTrue(cell.isHittable)
        cell.tap()
        let key = app.buttons["number-pad-\(solution[empty])"]
        for _ in 0..<3 where !key.isHittable { app.swipeUp() }
        XCTAssertTrue(key.isHittable)
        key.tap()
        let check = app.buttons["tutorial-check"]
        for _ in 0..<3 where !check.isHittable { app.swipeDown() }
        XCTAssertTrue(check.isHittable)
        check.tap()
        XCTAssertTrue(bank.label.contains("0 free tutorial"))
        let finish = app.buttons["tutorial-finish"]
        for _ in 0..<3 where !finish.isHittable { app.swipeUp() }
        XCTAssertTrue(finish.isHittable)
        finish.tap()
        XCTAssertTrue(app.descendants(matching: .any)["tutorial-result"].waitForExistence(timeout: 10))
        let done = app.buttons["tutorial-done"]
        XCTAssertTrue(done.isHittable)
        done.tap()
        XCTAssertTrue(wallet.waitForExistence(timeout: 10))
        XCTAssertTrue(wallet.label.contains("10 of 10"))
        XCTAssertFalse(open.exists)
        // Replay remains available in Profile, even after the reward has been claimed.
        app.openTab("Profile")
        let catalog = app.buttons["profile-tutorials"]
        app.assertReachable(catalog, "Tutorial catalog")
        catalog.tap()
        let replay = app.buttons["tutorial-starter"]
        XCTAssertTrue(replay.waitForExistence(timeout: 10) && replay.isHittable)
        replay.tap()
        XCTAssertTrue(bank.waitForExistence(timeout: 10))
        XCTAssertTrue(bank.label.contains("2 free tutorial"))
        app.buttons["tutorial-close"].tap()
        XCTAssertTrue(replay.waitForExistence(timeout: 10))
    }
}
