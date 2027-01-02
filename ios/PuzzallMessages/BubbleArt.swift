import PuzzallKit
import SwiftUI

/// The picture in a bubble: the puzzle's planet on the night sky.
@MainActor
enum BubbleArt {
    static func image(for kind: PuzzleKind) -> UIImage? {
        let renderer = ImageRenderer(content: PlanetBadge(kind: kind, size: 90)
            .frame(width: 300, height: 180)
            .background(LinearGradient(colors: [Theme.spaceTop, Theme.space], startPoint: .top, endPoint: .bottom)))
        renderer.scale = 3
        return renderer.uiImage
    }
}
