import XCTest

/// Every puzzle type, in the app's order, by the raw values used in accessibility identifiers.
let allKinds = ["sudoku", "futoshiki", "takuzu", "nonogram", "latinSquare",
                "magicSquare", "maze", "pegSolitaire", "shapeFit", "sowing", "queens", "mapColouring", "knightsTour", "storehouseSowing",
                "towerOfHanoi", "waterJugs", "skyscrapers", "kropki", "jigsawSudoku", "sumCages", "cageMath", "lightUp", "loneNumbers"]

/// The day and player seed UI tests run with (`-today`, `-player-seed`), so the daily ladder is
/// known, and that player's first (Lunar) five puzzle types in the app's order. `DailySetTests`
/// pins the same set in the engine.
let testDay = "2027-01-19"
let testPlayer = "1"
let testDayKinds = ["sudoku", "futoshiki", "knightsTour", "sumCages", "loneNumbers"]

extension XCUIApplication {
    /// The app on `testDay`, so the Today tab's daily ladder is the same on every run.
    @MainActor
    static func onTestDay() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-today", testDay, "-player-seed", testPlayer]
        return app
    }

    /// Stable route identifiers on the native TabContent and wide rail. Older
    /// system versions can expose only the native title, never a hidden control.
    func tabButton(_ name: String) -> XCUIElement {
        let id = "tab-\(name == "Explore" ? "expedition" : name.lowercased())"
        let matches = buttons.matching(identifier: id)
        let identified = matches.firstMatch
        // Even a unique identifier can belong to the hidden system item.
        // The native simulator reported a hit point of (-1,-1) for that
        // element while the real title button was separately exposed.
        for index in 0..<matches.count {
            let candidate = matches.element(boundBy: index)
            if candidate.isEnabled && candidate.isHittable { return candidate }
        }
        let titles = [name]
        let native = tabBars.buttons.matching(NSPredicate(format: "label IN %@", titles))
        for index in 0..<native.count {
            let candidate = native.element(boundBy: index)
            if candidate.isEnabled && candidate.isHittable { return candidate }
        }
        // Existence-only assertions can still inspect the hidden identifier.
        // openTab below never taps it.
        return identified
    }

    /// Where the tab bar starts, or nil while it's hidden. Today rises above this, so measure a
    /// tab beside it.
    var hasVerticalTabRail: Bool {
        let first = tabButton("Explore"), last = tabButton("League")
        return first.exists && last.exists && abs(first.frame.midX - last.frame.midX) < 8 &&
            abs(first.frame.midY - last.frame.midY) > 40
    }

    /// Snapshot the real visible navigation geometry once per assertion.
    /// Repeated XCUI queries of each tab/frame are especially costly on the
    /// hosted simulator (all three catalogue tours inspect every puzzle).
    private struct NavigationBounds {
        let window: CGRect
        let rail: CGRect?
        let tabBarTop: CGFloat?
        let resume: CGRect?

        func contentBottom(identifier: String, frame: CGRect) -> CGFloat? {
            guard let resume, identifier != "today-continue" else { return tabBarTop }
            if rail != nil && (frame.maxX <= resume.minX || frame.minX >= resume.maxX) { return nil }
            return resume.minY
        }
    }

    private func navigationBounds() -> NavigationBounds {
        let first = tabButton("Explore"), last = tabButton("League")
        let firstFrame = first.exists ? first.frame : nil
        let lastFrame = last.exists ? last.frame : nil
        let window = windows.firstMatch.frame
        let rail: CGRect?
        if let firstFrame, let lastFrame,
           abs(firstFrame.midX - lastFrame.midX) < 8 && abs(firstFrame.midY - lastFrame.midY) > 40 {
            rail = firstFrame
        } else { rail = nil }
        let tabTop = firstFrame.flatMap { frame -> CGFloat? in
            guard rail == nil, frame.midY > window.midY else { return nil }
            let today = tabButton("Today")
            return today.exists && today.isHittable ? min(frame.minY, today.frame.minY) : frame.minY
        }
        let accessory = buttons["today-continue"]
        let resume = accessory.exists && accessory.isHittable ? accessory.frame : nil
        return NavigationBounds(window: window, rail: rail, tabBarTop: tabTop, resume: resume)
    }

    @MainActor
    func openTab(_ name: String, promotionMayCoverTab: Bool = false, file: StaticString = #filePath, line: UInt = #line) {
        // Secondary destinations are actual header actions, never synthetic tabs.
        let profileClose = buttons["profile-close"]
        if name == "Profile" {
            let avatar = buttons["root-profile"]
            if profileClose.exists || navigationBars["Profile"].exists {
                waitForPlayable(profileClose, file: file, line: line)
                return
            }
            if !avatar.isHittable { scrollToTop() }
            waitForPlayable(avatar, file: file, line: line)
            guard avatar.isHittable else { return }
            avatar.tap()
            waitForPlayable(profileClose, file: file, line: line)
            return
        }
        // Profile Close is pinned in the native navigation bar. Never use
        // a hidden tab or shortcut to leave it.
        if profileClose.exists || navigationBars["Profile"].exists {
            waitForPlayable(profileClose, file: file, line: line)
            guard profileClose.isHittable else { return }
            profileClose.tap()
        }
        if name == "Atlas" || name == "Expedition" {
            // If a child page within Atlas was open, return using the actual
            // Back control before selecting the collection again.
            for _ in 0..<3 where !buttons["atlas-explore"].exists && tabButton("Explore").isSelected {
                let back = navigationBars.buttons.firstMatch
                guard back.exists && back.isHittable else { break }
                goBack(file: file, line: line)
            }
            if buttons["atlas-explore"].exists {
                let back = buttons["atlas-explore"]
                if !back.isHittable { scrollToTop() }
                waitForPlayable(back, file: file, line: line)
                guard back.isHittable else { return }
                back.tap()
            } else if !tabButton("Explore").isSelected {
                openTab("Explore", file: file, line: line)
            }
            let atlas = buttons["explore-atlas"]
            if !atlas.isHittable { scrollToTop() }
            waitForPlayable(atlas, file: file, line: line)
            if name == "Atlas" {
                guard atlas.isHittable else { return }
                atlas.tap()
                waitForPlayable(buttons["atlas-explore"], file: file, line: line)
            }
            XCTAssertTrue(tabButton("Explore").isSelected, file: file, line: line)
            return
        }
        let visible = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let candidate = self.tabButton(name)
            return candidate.exists && candidate.isEnabled && candidate.isHittable
        }, object: nil)
        guard XCTWaiter.wait(for: [visible], timeout: 10) == .completed else {
            XCTFail("visible tab \(name) not found in \(String(debugDescription.prefix(4000)))", file: file, line: line)
            return
        }
        let tab = tabButton(name)
        guard tab.isEnabled && tab.isHittable else {
            XCTFail("tab \(name) ceased to be hittable", file: file, line: line)
            return
        }
        tab.tap()
        let selected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            if promotionMayCoverTab {
                // Switching to League can immediately present the real promotion.
                let flight = self.descendants(matching: .any)["space-flight"]
                if flight.exists && flight.isEnabled && flight.isHittable &&
                    flight.label.hasPrefix("Promoted to ") { return true }
            }
            let candidate = self.tabButton(name)
            return candidate.exists && candidate.isSelected
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: 10), .completed,
                       "visible tab \(name) is selected", file: file, line: line)
    }

    /// The brand host mounts the destination behind the sweep. UIKit may
    /// expose that disabled tree before it is playable, so existence alone
    /// is not a launch-ready signal. Wait for the real, usable Today control.
    /// The dedicated startup tests intentionally do not call this helper.
    @MainActor
    func waitForGameLanding(file: StaticString = #filePath, line: UInt = #line) {
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let today = self.tabButton("Today")
            return today.exists && today.isEnabled && today.isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 15), .completed,
                       "real Today navigation is playable after launch", file: file, line: line)
    }

    /// Wait for the actual visible control, not merely early AX existence under
    /// the startup artwork. In a pinned flight this is the real modal button.
    @MainActor
    func waitForPlayable(_ element: XCUIElement, timeout: TimeInterval = 15,
                         file: StaticString = #filePath, line: UInt = #line) {
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            element.exists && element.isEnabled && element.isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: timeout), .completed,
                       "actual visible control is playable: \(element)", file: file, line: line)
    }

    /// The notch Button and its accessible label can share one identifier in
    /// UIKit's tree. Select the actual interactive element, rather than the
    /// ambiguous Any query; on a non-shoulder layout the readout is not a Button.
    func photonBalance() -> XCUIElement {
        let buttons = self.buttons.matching(identifier: "token-bank")
        if buttons.count == 1 { return buttons.firstMatch }
        for index in 0..<buttons.count where buttons.element(boundBy: index).isHittable {
            return buttons.element(boundBy: index)
        }
        return descendants(matching: .any).matching(identifier: "token-bank").firstMatch
    }

    /// Goes back one page with the navigation bar's back button.
    @MainActor
    func goBack(file: StaticString = #filePath, line: UInt = #line) {
        let candidates = [buttons["BackButton"], navigationBars.buttons.element(boundBy: 0), buttons["Back"]]
        guard let back = candidates.first(where: { $0.waitForExistence(timeout: 3) && $0.isHittable }) else {
            XCTFail("no back button in \(String(debugDescription.prefix(4000)))", file: file, line: line)
            return
        }
        back.tap()
    }

    /// Opens a pack's sheet the way a player does: the Worlds tab, scroll down the list to the pack, tap it.
    @MainActor
    func openPack(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        openTab("Atlas", file: file, line: line)
        scrollToTop()
        let pack = buttons["pack-\(id)"]
        assertReachable(pack, "pack \(id)", file: file, line: line)
        pack.tap()
    }

    /// Opens the Archive the way a player does: Profile, then Archive.
    @MainActor
    func openArchive(file: StaticString = #filePath, line: UInt = #line) {
        openTab("Profile", file: file, line: line)
        let archive = buttons["profile-archive"]
        // A tab keeps its place, so Profile may still show a page opened earlier. Pressing the
        // current tab goes back to its first page.
        if !archive.waitForExistence(timeout: 5) { openTab("Profile", file: file, line: line) }
        XCTAssertTrue(archive.waitForExistence(timeout: 5), "Archive on Profile", file: file, line: line)
        archive.tap()
    }

    /// Opens the sky the way a player does: Profile, Day streak, then a reward's tile. Returns
    /// its canvas.
    @MainActor
    @discardableResult
    func openSky(on reward: String = "star", file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        openTab("Profile", file: file, line: line)
        let streak = buttons["profile-streak"]
        XCTAssertTrue(streak.waitForExistence(timeout: 10), "day streak tile", file: file, line: line)
        streak.tap()
        let entry = buttons["streak-\(reward)"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5), "\(reward) tile", file: file, line: line)
        entry.tap()
        let canvas = descendants(matching: .any)["sky-canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 5), "the sky", file: file, line: line)
        return canvas
    }

    /// Closes How to play if it opened by itself, as it does the first time a player meets a
    /// puzzle type. Call it once the board has loaded.
    @MainActor
    func dismissFirstRules(file: StaticString = #filePath, line: UInt = #line) {
        let gotIt = buttons["rules-got-it"]
        guard gotIt.waitForExistence(timeout: 3) else { return }
        // The accessibility element can exist while the sheet is still presenting.
        let visible = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: gotIt)
        if XCTWaiter.wait(for: [visible], timeout: 5) != .completed {
            // A compact system sheet may need expanding (for example on a
            // short screen). Use its actual visible grabber, never tap
            // through the sheet or force an inaccessible action.
            let grabber = buttons["Sheet Grabber"]
            guard grabber.exists, grabber.isHittable else {
                XCTFail("rules button is not reachable: \(gotIt.debugDescription)", file: file, line: line)
                return
            }
            grabber.swipeUp(velocity: .slow)
            let expanded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: gotIt)
            guard XCTWaiter.wait(for: [expanded], timeout: 5) == .completed else {
                XCTFail("rules button is not reachable after expanding: \(gotIt.debugDescription)", file: file, line: line)
                return
            }
        }
        XCTAssertTrue(gotIt.isHittable, "rules button is visible", file: file, line: line)
        XCTAssertGreaterThanOrEqual(gotIt.frame.height, 44, "Rules dismissal has a real touch target", file: file, line: line)
        XCTAssertGreaterThanOrEqual(gotIt.frame.width, 44, "Rules dismissal has a real touch target", file: file, line: line)
        gotIt.tap()
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: gotIt)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 5), .completed, "rules closed", file: file, line: line)
    }

    /// Use the game's single real Dev-save control, with one tap at most.
    /// Its accessibility state and actual normal/Dev marker must agree.
    @MainActor
    func setVisibleDevSave(_ enabled: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let row = buttons["dev-save-toggle"]
        guard row.waitForExistence(timeout: 5), row.isHittable else {
            XCTFail("Dev save row is not visible", file: file, line: line); return
        }
        let expected = enabled ? "On" : "Off"
        if row.value as? String != expected { row.tap() }
        let marker = staticTexts[enabled ? "dev-save-active" : "dev-save-normal"]
        XCTAssertTrue(marker.waitForExistence(timeout: 10), "Actual save changed", file: file, line: line)
        XCTAssertEqual(row.value as? String, expected, file: file, line: line)
        XCTAssertFalse(staticTexts[enabled ? "dev-save-normal" : "dev-save-active"].exists,
                       "Only the selected save is active", file: file, line: line)
    }

    /// Makes one move on an open number puzzle, which starts its clock.
    @MainActor
    func enterOneNumber(file: StaticString = #filePath, line: UInt = #line) {
        let cell = descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'number-grid-cell-' AND label CONTAINS ', empty'")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 30), "an empty cell", file: file, line: line)
        // By its place on the board: an empty Sudoku cell draws nothing, and has reported no frame.
        let cells = descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'number-grid-cell-'"))
        let count = cells.count, size = Int(Double(count).squareRoot().rounded())
        guard size > 1, let index = Int(cell.identifier.dropFirst("number-grid-cell-".count)) else {
            XCTFail("no number board", file: file, line: line)
            return
        }
        let first = cells["number-grid-cell-0"].frame, last = cells["number-grid-cell-\(count - 1)"].frame
        let step = (last.midX - first.midX) / CGFloat(size - 1)
        coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: first.midX + step * CGFloat(index % size),
                                                                    dy: first.midY + step * CGFloat(index / size))).tap()
        buttons["number-pad-1"].tap()
    }

    /// Closes the open sheet with its close button and waits for it to go.
    @MainActor
    func closeSheet(file: StaticString = #filePath, line: UInt = #line) {
        let close = buttons["sheet-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5), "sheet has a close button", file: file, line: line)
        close.tap()
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: close)
        // A sheet at a partial height (the difficulty sheet sits at 72%) takes longer to animate away on the
        // iOS 26 simulator of a busy hosted Mac: there it took over 5 seconds, then closed. It must still close.
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 15), .completed, "sheet closed", file: file, line: line)
    }

    /// Asserts an element is fully on screen: visible, and not under the tab bar.
    @MainActor
    /// Scrolls down (never up) until `element` sits fully on screen above the tab bar, then checks it
    /// as `assertOnScreen` does. Lists that grow with the puzzle types scroll; walk them top to bottom.
    func assertReachable(_ element: XCUIElement, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        // Lazy grids only create a tile once it scrolls near the screen.
        // Keep the full 40-gesture search for an off-screen target, but if a
        // visible target repeatedly stays at the exact same clipped position,
        // the scroll has reached its limit. Stop and preserve the final
        // strict geometry failure instead of wasting 37 identical swipes.
        var bounds: NavigationBounds?
        var previousFrame: CGRect?
        var stationary = 0
        for _ in 0..<40 {
            if element.exists && element.isHittable {
                let frame = element.frame
                if bounds == nil { bounds = navigationBounds() }
                let top = bounds?.contentBottom(identifier: element.identifier, frame: frame)
                if frame.maxY <= (top ?? .infinity) + 1 { break }
                if frame.height > 0, let previousFrame, abs(previousFrame.minY - frame.minY) < 1 &&
                    abs(previousFrame.maxY - frame.maxY) < 1 {
                    stationary += 1
                } else { stationary = 0 }
                previousFrame = frame
                if stationary >= 3 {
                    // Re-read the actual native accessory before the final
                    // assertion; it can settle while the last scroll ends.
                    break
                }
            } else { previousFrame = nil; stationary = 0; bounds = nil }
            swipeUp(velocity: .slow)
        }
        assertOnScreen(element, what, file: file, line: line)
    }

    /// Back to the top of a scrolled tab.
    func scrollToTop() {
        for _ in 0..<4 { swipeDown(velocity: .fast) }
    }

    func assertOnScreen(_ element: XCUIElement, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        guard element.waitForExistence(timeout: 10) else {
            XCTFail("\(what) exists", file: file, line: line)
            return
        }
        XCTAssertTrue(element.isHittable, "\(what) is on screen", file: file, line: line)
        let identifier = element.identifier, frame = element.frame
        let bounds = navigationBounds()
        if let rail = bounds.rail, !identifier.hasPrefix("tab-") {
            if rail.midX < bounds.window.midX {
                XCTAssertGreaterThanOrEqual(frame.minX + 1, rail.maxX, "\(what) clears leading rail", file: file, line: line)
            } else {
                XCTAssertLessThanOrEqual(frame.maxX, rail.minX + 1, "\(what) clears trailing rail", file: file, line: line)
            }
        }
        if let top = bounds.contentBottom(identifier: identifier, frame: frame) {
            XCTAssertLessThanOrEqual(frame.maxY, top + 1,
                                     "\(what) ends above the bars at the bottom (\(frame) vs \(top))", file: file, line: line)
        }
    }

}

extension XCTestCase {
    @MainActor
    func attachScreenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

