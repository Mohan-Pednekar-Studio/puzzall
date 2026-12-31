import UIKit
import XCTest
@testable import Puzzall

final class TabArtTests: XCTestCase {
    /// The real compiled asset catalogue supplies both state variants; no
    /// bespoke navigation renderer or multicolour image overrides system tint.
    func testEveryPrimaryTabHasDistinctNativeTemplateAssets() {
        var names = Set<String>()
        for tab in AppTab.nativeOrder {
            for selected in [false, true] {
                guard let name = tab.iconAsset(selected: selected) else { XCTFail("Missing icon"); continue }
                XCTAssertTrue(names.insert(name).inserted)
                let icon = UIImage(named: name)
                XCTAssertNotNil(icon, name)
                XCTAssertEqual(icon?.renderingMode, .alwaysTemplate)
                XCTAssertEqual(icon?.size.width, 24)
                XCTAssertEqual(icon?.size.height, 24)
            }
        }
        XCTAssertEqual(names.count, 8)
        XCTAssertNil(AppTab.profile.iconAsset(selected: false))
    }

    /// The system files Puzzall under games and offers it Game Mode.
    func testTheAppIsRegisteredAsAGame() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertEqual(info["LSApplicationCategoryType"] as? String, "public.app-category.puzzle-games")
        XCTAssertEqual(info["LSSupportsGameMode"] as? Bool, true)
        XCTAssertEqual(info["GCSupportsGameMode"] as? Bool, true)
    }
}
