import PuzzleCore
import SwiftUI

/// Device-local presentation only. Never put this preference in player
/// progress, a canonical transaction, or the Dev save.
enum GameNavigationStyle: String, CaseIterable, Hashable {
    case classic
    case liquidGlass

    static let storageKey = "puzzall.navigation.style"

    var title: String { self == .classic ? "Classic" : "Liquid Glass" }

    static var liquidGlassAvailable: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    func effective(liquidGlassAvailable: Bool) -> Self {
        self == .liquidGlass && liquidGlassAvailable ? .liquidGlass : .classic
    }

    func usesNativeBar(navigation: AdaptiveNavigation, liquidGlassAvailable: Bool) -> Bool {
        !navigation.isSide && effective(liquidGlassAvailable: liquidGlassAvailable) == .liquidGlass
    }

    func usesClassicResume(navigation: AdaptiveNavigation, typeSize: DynamicTypeSize,
                           liquidGlassAvailable: Bool) -> Bool {
        !navigation.isSide && !typeSize.isAccessibilitySize &&
            !usesNativeBar(navigation: navigation, liquidGlassAvailable: liquidGlassAvailable)
    }
}

/// Five stable internal routes, three primary destinations. Atlas belongs to
/// Explore; Profile is reached from the headers, not a fourth tab.
enum AppTab: String, CaseIterable, Hashable {
    // Keep the existing route/identifier for saved navigation and deep links.
    case worlds, expedition, today, league, profile

    static let nativeOrder: [AppTab] = [.expedition, .today, .league]
    /// Preserve the identity and order of all existing GameStacks.
    static let routeOrder: [AppTab] = [.worlds, .expedition, .today, .profile, .league]

    var primary: AppTab? {
        switch self {
        case .worlds, .expedition: .expedition
        case .today, .league: self
        case .profile: nil
        }
    }

    /// The native bar keeps all GameStack identities, but only one Explore
    /// leaf is exposed. The Profile route is made selectable only while its
    /// entire tab bar is hidden (header Close returns to the prior route).
    static func nativeVisibleRoutes(selected: AppTab) -> [AppTab] {
        routeOrder.filter { place in
            switch place {
            case .worlds: selected == .worlds
            case .expedition: selected != .worlds
            case .profile: selected == .profile
            case .today, .league: true
            }
        }
    }

    var primaryTitle: String { primary == .expedition ? "Explore" : title }
    var primarySymbol: String { primary == .expedition ? "location.north.fill" : largeViewerSymbol }
    var primaryIdentifier: String { "tab-\((primary ?? self).rawValue)" }

    var title: String {
        switch self {
        case .worlds: "Atlas"
        case .expedition: "Expedition"
        case .today: "Today"
        case .league: "League"
        case .profile: "Profile"
        }
    }

    /// The tab's drawing. Today has none: it shows the current level's body.
    var art: TabArt? {
        switch self {
        case .worlds: .world
        case .expedition: .rocket
        case .today: nil
        case .league: .trophy
        case .profile: .helmet
        }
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

/// Classic compact navigation and the wide-device rail use the original console artwork.
/// Liquid Glass leaves the actual native TabView bar visible instead.
/// The console uses Explore and a distinct League destination around
/// Today, a large body (`LevelBody`) in a dome that rises out of the middle of the console. The
/// chosen tab's emblem lifts off a lit landing pad, and the others wait dimmed. The system bar can't draw one tab larger than the rest, so this is our own;
/// it keeps what the system bar gives for free: the tab bar and selected traits for VoiceOver, the
/// large content viewer at accessibility text sizes, room for the home indicator, and a tap on the
/// current tab to go back to its first page.
///
/// The root reserves its full silhouette once; it is hidden during games.
/// Switching tabs is navigation: no haptic (see HAPTICS.md).
struct CosmicTabBar: View {
    /// The bar's height above the home indicator.
    static let height: CGFloat = 56
    /// How far Today rises above the bar.
    static let rise: CGFloat = 24

    let selection: AppTab
    /// The player's current daily level, shown by Today.
    let level: Difficulty
    /// Last week's league result is waiting to be seen.
    let leagueNews: Bool
    var dailyWaiting = false
    var leagueWaiting = false
    var vertical = false
    let choose: (AppTab) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func title(for tab: AppTab) -> String { tab.primaryTitle }

    var body: some View {
        Group {
            if vertical {
                VStack(spacing: 10) {
                    ForEach(AppTab.nativeOrder, id: \.self) { tab in tabButton(tab) }
                }
                .frame(maxWidth: CGFloat(AdaptiveDisplayLayout.railWidth), maxHeight: .infinity)
                .background {
                    LinearGradient(colors: [Theme.spaceTop, Theme.space], startPoint: .top, endPoint: .bottom)
                        .overlay(Rectangle().strokeBorder(Theme.panelStroke))
                        .ignoresSafeArea(edges: [.top, .bottom])
                }
            } else {
                compactConsole
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.62), value: selection)
        // Past this size, touching and holding a tab shows it large instead, as in the system bar.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    /// Reserve the full interactive silhouette, including Today's dome.
    /// Slot widths and artwork use the same actual destination order.
    private var compactConsole: some View {
        GeometryReader { geometry in
            let order = AppTab.nativeOrder
            let count = CGFloat(order.count)
            let barWidth = max(0, min(geometry.size.width, 560))
            let slotWidth = barWidth / count
            let groupCount = CGFloat(order.count - 1)
            let gap = min(8, slotWidth)
            let groupWidth = max(0, slotWidth * groupCount - gap / 2)
            let todayX = (CGFloat(order.firstIndex(of: .today) ?? 0) + 0.5) * slotWidth
            let center = groupWidth > 0 ? min(1, max(0, todayX / groupWidth)) : 0.5

            HStack(alignment: .bottom, spacing: 0) {
                ForEach(order, id: \.self) { tab in
                    tabButton(tab).frame(width: slotWidth)
                }
            }
            .frame(width: barWidth, height: Self.height + Self.rise, alignment: .bottom)
            .background(alignment: .bottom) {
                // SwiftUI mirrors Shape paths and HStack placement on iOS 17+.
                // Supply the logical leading-relative center exactly once.
                HStack(spacing: gap) {
                    ConsolePanel(domeFraction: center)
                        .frame(width: groupWidth)
                    LeagueNavPill(selected: selection == .league)
                        .padding(.vertical, 2)
                        .frame(width: max(0, slotWidth - gap / 2))
                }
                .frame(width: barWidth, height: Self.height)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: Self.height + Self.rise)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        Button { choose(tab) } label: { label(tab) }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(title(for: tab))
            .accessibilityValue(tab == .league && leagueNews ? "Last week's result is in" :
                                (tab == .today && dailyWaiting) || (tab == .league && leagueWaiting) ? "Puzzle available" : "")
            .accessibilityAddTraits(tab == selection.primary ? .isSelected : [])
            .accessibilityIdentifier(tab.primaryIdentifier)
            .accessibilityShowsLargeContentViewer { Label(title(for: tab), systemImage: tab.largeViewerSymbol) }
    }

    private func label(_ tab: AppTab) -> some View {
        let isSelected = tab == selection.primary
        return VStack(spacing: 2) {
            if tab == .today {
                TodayBody(level: level, isSelected: isSelected)
                    .overlay(alignment: .topTrailing) {
                        if dailyWaiting && !isSelected { PuzzleReadyDot().offset(x: 3, y: 0) }
                    }
            } else {
                emblem(tab, isSelected: isSelected)
            }
            Text(title(for: tab))
                .font(.system(.caption2, design: .rounded, weight: isSelected ? .heavy : .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(isSelected ? .white : .white.opacity(0.65))
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
        .frame(height: vertical ? (tab == .today ? 76 : 64) : (tab == .today ? Self.height + Self.rise : Self.height), alignment: .bottom)
        .background {
            if tab == .league && vertical {
                LeagueNavPill(selected: isSelected).padding(6)
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func emblem(_ tab: AppTab, isSelected: Bool) -> some View {
        if let art = tab.art {
            TabEmblem(art: art, size: 30)
                .saturation(isSelected ? 1 : 0.6)
                .opacity(isSelected ? 1 : 0.7)
                .scaleEffect(isSelected ? 1.1 : 1, anchor: .bottom)
                .offset(y: isSelected ? -4 : 0)
                .background(alignment: .bottom) {
                    // The landing pad: a pool of light, and a bright edge that shows without colour.
                    ZStack {
                        Ellipse().fill(art.glow.opacity(0.55)).frame(width: 48, height: 18).blur(radius: 6)
                        Capsule().fill(.white).frame(width: 20, height: 2)
                            .shadow(color: art.glow, radius: 3)
                            .offset(y: 8)
                    }
                    .opacity(isSelected ? 1 : 0)
                }
                .overlay(alignment: .topTrailing) {
                    if tab == .league && leagueNews { NewsBadge().offset(x: 3, y: -2) }
                    else if tab == .league && leagueWaiting && !isSelected { PuzzleReadyDot().offset(x: 3, y: -2) }
                }
        }
    }
}

/// A quiet indicator, not a warning, with its own accessible tab value.
private struct PuzzleReadyDot: View {
    var body: some View {
        Circle().fill(.cyan.opacity(0.85)).frame(width: 7, height: 7)
            .overlay { Circle().strokeBorder(.white.opacity(0.65), lineWidth: 1) }
            .accessibilityHidden(true).allowsHitTesting(false)
    }
}

/// Something waits behind this tab.
private struct NewsBadge: View {
    var body: some View {
        Text("!")
            .font(.system(size: 10, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: 14, height: 14)
            .background(LinearGradient(colors: [.orange, .red], startPoint: .top, endPoint: .bottom), in: Circle())
            .overlay { Circle().strokeBorder(.white, lineWidth: 1.5) }
    }
}

/// The console behind the tabs: dark glass with a lit rim that arches over Today.
private struct LeagueNavPill: View {
    let selected: Bool

    var body: some View {
        Capsule()
            .fill(LinearGradient(colors: [Color.indigo.opacity(selected ? 0.68 : 0.35),
                                          Theme.space], startPoint: .top, endPoint: .bottom))
            .overlay { Capsule().strokeBorder(.mint.opacity(selected ? 0.9 : 0.45), lineWidth: 1.5) }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

private struct ConsolePanel: View {
    var domeFraction: CGFloat = 0.5
    var body: some View {
        ZStack {
            ConsoleShape(domeFraction: domeFraction)
                .fill(LinearGradient(colors: [Color(red: 0.17, green: 0.12, blue: 0.38), Color(red: 0.07, green: 0.05, blue: 0.19)],
                                     startPoint: .top, endPoint: .bottom))
            // A second, fainter line inside the rim gives the panel its edge.
            ConsoleRim(domeFraction: domeFraction).stroke(.white.opacity(0.10), lineWidth: 1).offset(y: 4)
            ConsoleRim(domeFraction: domeFraction)
                .stroke(rim, lineWidth: 2)
                .shadow(color: Theme.difficultyTint.opacity(0.7), radius: 5)
        }
        .accessibilityHidden(true)
    }

    /// Brightest around Today.
    private var rim: LinearGradient {
        let edge = Color(red: 0.38, green: 0.30, blue: 0.72), light = Color(red: 0.55, green: 0.88, blue: 1.0)
        return LinearGradient(stops: [.init(color: edge, location: 0), .init(color: Theme.difficultyTint, location: 0.32),
                                      .init(color: light, location: 0.5), .init(color: Theme.difficultyTint, location: 0.68),
                                      .init(color: edge, location: 1)],
                              startPoint: .leading, endPoint: .trailing)
    }
}

/// The console's top edge: level at each side, with a dome over the middle that is as tall as
/// Today's rise. The dome sits above the shape's own rectangle.
private struct ConsoleRim: Shape {
    var domeFraction: CGFloat = 0.5
    func path(in rect: CGRect) -> Path {
        let middle = rect.minX + rect.width * domeFraction, top: CGFloat = rect.minY, peak: CGFloat = rect.minY - CosmicTabBar.rise + 1
        let half = max(0, min(58, middle - rect.minX, rect.maxX - middle))
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: top))
        path.addLine(to: CGPoint(x: middle - half, y: top))
        path.addCurve(to: CGPoint(x: middle, y: peak),
                      control1: CGPoint(x: middle - half * 36 / 58, y: top), control2: CGPoint(x: middle - half * 34 / 58, y: peak))
        path.addCurve(to: CGPoint(x: middle + half, y: top),
                      control1: CGPoint(x: middle + half * 34 / 58, y: peak), control2: CGPoint(x: middle + half * 36 / 58, y: top))
        path.addLine(to: CGPoint(x: rect.maxX, y: top))
        return path
    }
}

private struct ConsoleShape: Shape {
    var domeFraction: CGFloat = 0.5
    func path(in rect: CGRect) -> Path {
        var path = ConsoleRim(domeFraction: domeFraction).path(in: rect)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Today's large emblem in the tab bar: the body of the player's current daily level, as on the
/// Today page. A bright ring shows that it's the current tab; it is dimmer, with a faint ring, on
/// the others.
private struct TodayBody: View {
    let level: Difficulty
    let isSelected: Bool
    private let size: CGFloat = 52

    var body: some View {
        LevelBody(level: level, size: size - 4, glow: isSelected ? 1 : 0.3)
            .opacity(isSelected ? 1 : 0.75)
            .frame(width: size, height: size)
            // Its own patch of space, so the bar's edge doesn't cut through it.
            .background(Theme.space, in: Circle())
            .overlay { Circle().strokeBorder(.white.opacity(isSelected ? 0.95 : 0.3), lineWidth: isSelected ? 2 : 1) }
            .shadow(color: Theme.difficultyTint.opacity(isSelected ? 0.7 : 0), radius: 10)
    }
}

/// All navigation surfaces reserve space once at the root or via the native bar.
/// Keep old page call sites without double-insetting the Classic console.
extension View {
    func clearsTabBar() -> some View { self }
}

enum NativeResumeAccessory {
    static func supported(navigation: AdaptiveNavigation, typeSize: DynamicTypeSize) -> Bool {
        guard !navigation.isSide, !typeSize.isAccessibilitySize else { return false }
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
