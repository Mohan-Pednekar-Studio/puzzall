import XCTest

final class SoundSettingsUITests: XCTestCase {
    @MainActor
    private func assertChange(_ control: XCUIElement, to state: String,
                              file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(control.isHittable, file: file, line: line)
        control.tap()
        let changed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", state), object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed,
                       file: file, line: line)
        XCTAssertEqual(control.value as? String, state, file: file, line: line)
    }

    @MainActor
    func testSoundToggleDoesNotChangeHaptics() {
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-sample-dailies", "0"]
        app.launch()
        app.openTab("Profile")
        app.buttons["profile-settings"].tap()
        let sounds = app.buttons["settings-sounds"]
        let haptics = app.buttons["Haptic feedback"]
        let music = app.buttons["settings-music"]
        app.assertReachable(sounds, "sound effects toggle")
        XCTAssertTrue(haptics.exists)
        XCTAssertTrue(music.exists)
        XCTAssertEqual(sounds.value as? String, "On")
        XCTAssertEqual(haptics.value as? String, "On")
        let originalMusic = music.value as? String
        assertChange(sounds, to: "Off")
        XCTAssertEqual(haptics.value as? String, "On")
        XCTAssertEqual(music.value as? String, originalMusic)
        app.assertReachable(haptics, "haptic feedback toggle")
        assertChange(haptics, to: "Off")
        XCTAssertEqual(sounds.value as? String, "Off")
        XCTAssertEqual(music.value as? String, originalMusic)
        assertChange(haptics, to: "On")
        XCTAssertEqual(sounds.value as? String, "Off")
        assertChange(sounds, to: "On")
        XCTAssertEqual(haptics.value as? String, "On")
        XCTAssertEqual(music.value as? String, originalMusic)
    }

    @MainActor
    func testMusicIsIndependent() {
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-sample-dailies", "0"]
        app.launch()
        app.openTab("Profile")
        app.buttons["profile-settings"].tap()
        let music = app.buttons["settings-music"]
        let sounds = app.buttons["settings-sounds"]
        let haptics = app.buttons["Haptic feedback"]
        app.assertReachable(music, "music toggle")
        let sound = sounds.value as? String
        let haptic = haptics.value as? String
        XCTAssertEqual(music.value as? String, "Off")
        assertChange(music, to: "On")
        XCTAssertEqual(sounds.value as? String, sound)
        XCTAssertEqual(haptics.value as? String, haptic)
        let slider = app.sliders["settings-music-volume"]
        app.assertReachable(slider, "music volume")
        let oldVolume = slider.value as? String
        slider.adjust(toNormalizedSliderPosition: 0.7)
        XCTAssertNotEqual(slider.value as? String, oldVolume)
        app.scrollToTop()
        app.assertReachable(music, "music toggle again")
        assertChange(music, to: "Off")
        XCTAssertEqual(sounds.value as? String, sound)
        XCTAssertEqual(haptics.value as? String, haptic)
    }
}
