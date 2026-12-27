import XCTest

final class SoundSettingsUITests: XCTestCase {
    @MainActor
    func testSoundToggleDoesNotChangeHaptics() {
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-sample-dailies", "0"]
        app.launch()
        app.openTab("Profile")
        app.buttons["profile-settings"].tap()
        let sounds = app.switches["settings-sounds"]
        let haptics = app.switches["Haptic feedback"]
        XCTAssertTrue(sounds.waitForExistence(timeout: 5))
        XCTAssertTrue(haptics.exists)
        let originalSound = sounds.value as? String
        let originalHaptic = haptics.value as? String
        XCTAssertTrue(sounds.isHittable)
        sounds.tap()
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", originalSound ?? ""), object: sounds)], timeout: 5)
        XCTAssertNotEqual(sounds.value as? String, originalSound)
        XCTAssertEqual(haptics.value as? String, originalHaptic)
        let switchedSound = sounds.value as? String
        XCTAssertTrue(haptics.isHittable)
        haptics.tap()
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", originalHaptic ?? ""), object: haptics)], timeout: 5)
        XCTAssertNotEqual(haptics.value as? String, originalHaptic)
        XCTAssertEqual(sounds.value as? String, switchedSound)
    }

    @MainActor
    func testMusicIsIndependent() {
        let app = XCUIApplication.onTestDay()
        app.launchArguments += ["-sample-dailies", "0"]
        app.launch()
        app.openTab("Profile")
        app.buttons["profile-settings"].tap()
        let music = app.switches["settings-music"]
        let sounds = app.switches["settings-sounds"]
        let haptics = app.switches["Haptic feedback"]
        app.assertReachable(music, "music toggle")
        let before = music.value as? String
        let sound = sounds.value as? String
        let haptic = haptics.value as? String
        XCTAssertEqual(before, "0")
        XCTAssertTrue(music.isHittable)
        music.tap()
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "1"), object: music)], timeout: 5)
        XCTAssertNotEqual(music.value as? String, before)
        XCTAssertEqual(sounds.value as? String, sound)
        XCTAssertEqual(haptics.value as? String, haptic)
        let slider = app.sliders["settings-music-volume"]
        app.assertReachable(slider, "music volume")
        let oldVolume = slider.value as? String
        slider.adjust(toNormalizedSliderPosition: 0.7)
        XCTAssertNotEqual(slider.value as? String, oldVolume)
        app.scrollToTop()
        app.assertReachable(music, "music toggle again")
        XCTAssertTrue(music.isHittable)
        music.tap()
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "0"), object: music)], timeout: 5)
        XCTAssertEqual(music.value as? String, "0")
        XCTAssertEqual(sounds.value as? String, sound)
        XCTAssertEqual(haptics.value as? String, haptic)
    }
}
