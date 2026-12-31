import PuzzleCore
import SwiftUI
import UIKit

/// Original game artwork only. SwiftUI still owns every native tab and its material.
@MainActor enum NativeTabArtwork {
    private struct Key: Hashable {
        let place: AppTab
        let level: String?
        let selected: Bool
        let scale: Int
    }
    private static var cache: [Key: UIImage] = [:]
    // A larger but bounded 30pt glyph canvas; the OS still decides the tab
    // bar's layout and accessibility. Keep equal dimensions in both states.
    private static let points: CGFloat = 30

    static func image(for place: AppTab, level: Difficulty?, selected: Bool,
                      displayScale: CGFloat, increasedContrast: Bool) -> UIImage? {
        guard !increasedContrast, place != .profile, displayScale.isFinite,
              place != .today || level != nil else { return nil }
        let scale = Int(min(3, max(1, displayScale)).rounded())
        let key = Key(place: place, level: place == .today ? level?.rawValue : nil,
                      selected: selected, scale: scale)
        if let cached = cache[key] { return cached }
        let renderer = ImageRenderer(content: artwork(place, level: level, selected: selected))
        renderer.scale = CGFloat(scale)
        guard let image = renderer.uiImage, let cg = image.cgImage,
              cg.width == Int(points) * scale, cg.height == Int(points) * scale else { return nil }
        let original = image.withRenderingMode(.alwaysOriginal)
        cache[key] = original
        return original
    }

    @ViewBuilder private static func artwork(_ place: AppTab, level: Difficulty?, selected: Bool) -> some View {
        switch place {
        case .today:
            if let level { LevelBody(level: level, size: points, glow: selected ? 1 : 0.60)
                .saturation(selected ? 1.12 : 1)
                .opacity(selected ? 1 : 0.94) }
        case .expedition: emblem(.rocket, selected: selected)
        case .worlds: emblem(.world, selected: selected)
        case .league: emblem(.trophy, selected: selected)
        case .profile: EmptyView()
        }
    }

    private static func emblem(_ art: TabArt, selected: Bool) -> some View {
        ZStack {
            // Use the original emblem's own accent as restrained light,
            // not another badge or a custom tab-bar background.
            RadialGradient(colors: [art.glow.opacity(selected ? 0.32 : 0.08), .clear],
                           center: .center, startRadius: 2, endRadius: points / 2)
            TabEmblem(art: art, size: points)
                .saturation(selected ? 1.16 : 1)
                .opacity(selected ? 1 : 0.94)
        }
        .frame(width: points, height: points)
    }
}
