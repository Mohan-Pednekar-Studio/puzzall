import PuzzleCore
import SwiftUI

/// Device-local presentation only. Never put this preference in player
/// progress, a canonical transaction, or the Dev save.
enum GameNavigationStyle: String, CaseIterable, Hashable {
    case classic
    case liquidGlass

    static let storageKey = "pentastellar.navigation.style"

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

/// The five stable route IDs in PentaStellar. Native navigation and the rail share one visual order.
/// Each tab is short enough to take in at a glance on any iPhone; deeper content (a pack's levels,
/// the archive, a planet's records, settings) opens on demand.
enum AppTab: String, CaseIterable, Hashable {
    // Keep the existing route/identifier for saved navigation and deep links.
    case worlds, expedition, today, league, profile

    /// Four main destinations followed by League, in either orientation.
    static let nativeOrder: [AppTab] = [.worlds, .expedition, .today, .profile, .league]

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
/// The console used four tabs with their own art (`TabArt`) around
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
    var journeyChapter: JourneyChapter = .inception
    let choose: (AppTab) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func title(for tab: AppTab) -> String { tab == .expedition ? journeyChapter.title : tab.title }

    var body: some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(alignment: .bottom, spacing: 0))
        layout {
            ForEach(AppTab.nativeOrder, id: \.self) { tab in
                Button { choose(tab) } label: { label(tab) }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel(title(for: tab))
                    .accessibilityValue(tab == .league && leagueNews ? "Last week's result is in" :
                                        (tab == .today && dailyWaiting) || (tab == .league && leagueWaiting) ? "Puzzle available" : "")
                    .accessibilityAddTraits(tab == selection ? .isSelected : [])
                    .accessibilityIdentifier("tab-\(tab.rawValue)")
                    .accessibilityShowsLargeContentViewer { Label(title(for: tab), systemImage: tab.largeViewerSymbol) }
            }
        }
        .frame(maxWidth: vertical ? CGFloat(AdaptiveDisplayLayout.railWidth) : 560)
        // On a wide window the same buttons occupy a side rail instead.
        .frame(height: vertical ? nil : Self.height, alignment: .bottom)
        .frame(maxWidth: vertical ? CGFloat(AdaptiveDisplayLayout.railWidth) : .infinity,
               maxHeight: vertical ? .infinity : nil)
        .background {
            if vertical {
                LinearGradient(colors: [Theme.spaceTop, Theme.space], startPoint: .top, endPoint: .bottom)
                    .overlay(Rectangle().strokeBorder(Theme.panelStroke))
                    .ignoresSafeArea(edges: [.top, .bottom])
            } else {
                ConsolePanel().ignoresSafeArea(edges: [.horizontal, .bottom])
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.62), value: selection)
        // Past this size, touching and holding a tab shows it large instead, as in the system bar.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    private func label(_ tab: AppTab) -> some View {
        let isSelected = tab == selection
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
private struct ConsolePanel: View {
    var body: some View {
        ZStack {
            ConsoleShape()
                .fill(LinearGradient(colors: [Color(red: 0.17, green: 0.12, blue: 0.38), Color(red: 0.07, green: 0.05, blue: 0.19)],
                                     startPoint: .top, endPoint: .bottom))
            // A second, fainter line inside the rim gives the panel its edge.
            ConsoleRim().stroke(.white.opacity(0.10), lineWidth: 1).offset(y: 4)
            ConsoleRim()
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
    func path(in rect: CGRect) -> Path {
        let middle: CGFloat = rect.midX, top: CGFloat = rect.minY, peak: CGFloat = rect.minY - CosmicTabBar.rise + 1
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: top))
        path.addLine(to: CGPoint(x: middle - 58, y: top))
        path.addCurve(to: CGPoint(x: middle, y: peak),
                      control1: CGPoint(x: middle - 36, y: top), control2: CGPoint(x: middle - 34, y: peak))
        path.addCurve(to: CGPoint(x: middle + 58, y: top),
                      control1: CGPoint(x: middle + 34, y: peak), control2: CGPoint(x: middle + 36, y: top))
        path.addLine(to: CGPoint(x: rect.maxX, y: top))
        return path
    }
}

private struct ConsoleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = ConsoleRim().path(in: rect)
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
