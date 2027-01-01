import PuzzallKit
import UIKit
import XCTest
@testable import Puzzall

final class NativeTabArtworkTests: XCTestCase {
    @MainActor func testOriginalArtworkAndNativeResolution() throws {
        for (place, level) in [(AppTab.today, Difficulty.beginner), (.expedition, .beginner), (.worlds, .beginner), (.league, .beginner)] {
            let active = try XCTUnwrap(NativeTabArtwork.image(for: place, level: level, selected: true, displayScale: 3, increasedContrast: false))
            let inactive = try XCTUnwrap(NativeTabArtwork.image(for: place, level: level, selected: false, displayScale: 3, increasedContrast: false))
            XCTAssertEqual(active.renderingMode, .alwaysOriginal)
            XCTAssertEqual(inactive.renderingMode, .alwaysOriginal)
            XCTAssertEqual(active.size, CGSize(width: 30, height: 30))
            XCTAssertEqual(active.cgImage?.width, 90)
            XCTAssertEqual(active.cgImage?.height, 90)
            XCTAssertEqual(inactive.size, active.size)
            XCTAssertEqual(inactive.cgImage?.width, active.cgImage?.width)
            XCTAssertNotEqual(active.pngData(), inactive.pngData())
            XCTAssertTrue(active === NativeTabArtwork.image(for: place, level: level, selected: true, displayScale: 3, increasedContrast: false))
            XCTAssertNil(NativeTabArtwork.image(for: place, level: level, selected: true, displayScale: 3, increasedContrast: true))
        }
        var dailyArtwork = Set<Data>()
        for difficulty in Difficulty.allCases {
            let image = try XCTUnwrap(NativeTabArtwork.image(for: .today, level: difficulty, selected: true, displayScale: 2, increasedContrast: false))
            XCTAssertEqual(image.cgImage?.width, 60)
            XCTAssertTrue(dailyArtwork.insert(try XCTUnwrap(image.pngData())).inserted)
        }
        XCTAssertEqual(dailyArtwork.count, Difficulty.allCases.count)
        XCTAssertNil(NativeTabArtwork.image(for: .profile, level: nil, selected: true, displayScale: 2, increasedContrast: false))
        XCTAssertNil(NativeTabArtwork.image(for: .today, level: nil, selected: true, displayScale: 2, increasedContrast: false))
        XCTAssertNil(NativeTabArtwork.image(for: .today, level: .beginner, selected: true, displayScale: .nan, increasedContrast: false))
    }
}
