import PuzzleCore
import SwiftUI

/// Five stable internal routes, four primary destinations. Today starts the
/// shared navigation group; League remains separate. Profile is a header action.
enum AppTab: String, CaseIterable, Hashable {
    // Keep the existing route/identifier for saved navigation and deep links.
    case worlds, expedition, today, league, profile

    static let nativeOrder: [AppTab] = [.today, .expedition, .worlds, .league]
    /// Keep every GameStack's stable route identity. Profile stays hidden except
    /// during its own presentation; League is still the last native Tab.
    static let routeOrder: [AppTab] = [.today, .expedition, .worlds, .profile, .league]

    var primary: AppTab? {
        self == .profile ? nil : self
    }

    /// Retain every native GameStack without rendering a duplicate Profile tab.
    static func nativeVisibleRoutes(selected: AppTab) -> [AppTab] {
        routeOrder.filter { $0 != .profile || selected == .profile }
    }

    var primaryTitle: String { self == .expedition ? "Explore" : title }
    var primarySymbol: String { largeViewerSymbol }
    var primaryIdentifier: String { "tab-\(rawValue)" }

    var title: String {
        switch self {
        case .worlds: "Atlas"
        case .expedition: "Expedition"
        case .today: "Today"
        case .league: "League"
        case .profile: "Profile"
        }
    }

    /// Accessible template fallbacks when original artwork is not appropriate.
    /// The system supplies tint, selection animation, accessibility and bar material.
    func iconAsset(selected: Bool) -> String? {
        let stem: String
        switch self {
        case .today: stem = "NavToday"
        case .expedition: stem = "NavExplore"
        case .worlds: stem = "NavAtlas"
        case .league: stem = "NavLeague"
        case .profile: return nil
        }
        return stem + (selected ? "Selected" : "")
    }

    /// Stands in for the drawing in the large content viewer, which can only show an image.
    var largeViewerSymbol: String {
        switch self {
        case .worlds: "globe.asia.australia.fill"
        case .expedition: "location.north.fill"
        case .today: "sun.max.fill"
        case .league: "trophy.fill"
        case .profile: "person.crop.circle.fill"
        }
    }
}

/// The system navigation owns its safe area. Existing page call sites need no extra inset.
extension View {
    func clearsTabBar() -> some View { self }
}

enum NativeResumeAccessory {
    static func supported(compact: Bool, typeSize: DynamicTypeSize) -> Bool {
        guard compact, !typeSize.isAccessibilitySize else { return false }
        if #available(iOS 26.1, *) { return true }
        return false
    }
}

private struct RootResumeAccessoryKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var usesRootResumeAccessory: Bool {
        get { self[RootResumeAccessoryKey.self] }
        set { self[RootResumeAccessoryKey.self] = newValue }
    }
}
