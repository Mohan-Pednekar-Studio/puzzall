import PuzzallKit
import SwiftUI

/// The reward sky the iPhone sent, on the wrist: the Digital Crown turns it, a drag looks
/// around. Same places as on the iPhone (`SkyMap`). Looking only: no haptic.
struct WatchSkyView: View {
    private let map: SkyMap
    private let summary: String
    private let days: [DayKey]
    private let bursts: Set<DayKey>
    @State private var camera: SkyCamera
    @State private var crown = 0.0
    @State private var dragged = CGSize.zero
    /// Falls back to false even when the system cancels the drag.
    @GestureState private var dragging = false
    @FocusState private var focused: Bool

    /// Radians the sky turns for one step of the Crown.
    private static let turn = 0.04

    /// Faint fixed dust spread evenly all round, so turning is visible in an empty sky.
    private static let dust: [SkyPoint] = (0..<220).map { index -> SkyPoint in
        let height = 1 - 2 * (Double(index) + 0.5) / 220
        let flat = (1 - height * height).squareRoot()
        let yaw = Double(index) * 2.399963
        return SkyPoint(flat * sin(yaw) * 9, height * 9, flat * cos(yaw) * 9)
    }

    init(sky: PublicSky) {
        let map = SkyMap(sky, today: DayKey(date: Date()))
        self.map = map
        days = map.days
        bursts = Set(sky.supernovae)
        summary = "Your sky: \(sky.stars.count) stars, \(map.constellations.count) constellations, "
            + "\(sky.nebulae.count) \(DailyRewards.tierRewardPlural), "
            + "\(sky.supernovae.count) \(DailyRewards.fullClearRewardPlural)"
        _camera = State(initialValue: SkyCamera(lookingAt: map.home))
    }

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in draw(&context, size: size) }
                .gesture(DragGesture(minimumDistance: 6)
                    .updating($dragging) { _, state, _ in state = true }
                    .onChanged { value in
                        camera = camera.dragged(dx: value.translation.width - dragged.width,
                                                dy: value.translation.height - dragged.height,
                                                focal: SkyCamera.focal(width: proxy.size.width,
                                                                       height: proxy.size.height))
                        dragged = value.translation
                    }
                    .onEnded { _ in dragged = .zero })
        }
        // A gesture the system cancels never ends, so forget where it was.
        .onChange(of: dragging) { _, active in if !active { dragged = .zero } }
        .background(Color.black)
        .ignoresSafeArea(edges: .bottom)
        .focusable()
        .focused($focused)
        .digitalCrownRotation($crown, from: -10_000, through: 10_000, by: 1, sensitivity: .low,
                              isContinuous: true, isHapticFeedbackEnabled: false)
        .onChange(of: crown) { old, new in
            // The wrap from one end of the range to the other isn't a turn.
            let step = new - old
            if abs(step) < 10_000 { camera = camera.turned(right: step * Self.turn, up: 0) }
        }
        .onAppear { focused = true }
        .accessibilityElement()
        .accessibilityLabel(summary)
        .accessibilityAdjustableAction { direction in
            camera = camera.turned(right: direction == .increment ? 0.5 : -0.5, up: 0)
        }
        .accessibilityIdentifier("tiny-sky-view")
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize) {
        let lens = camera.lens(width: size.width, height: size.height)

        /// Nil when behind the viewer, or farther off the screen than `radius` map units.
        func point(_ p: SkyPoint, radius: Double = 0.5) -> (at: CGPoint, scale: Double)? {
            guard let spot = lens.spot(p), lens.shows(spot, radius: radius) else { return nil }
            return (at: CGPoint(x: spot.x, y: spot.y), scale: spot.scale)
        }
        func disc(_ at: CGPoint, _ radius: Double) -> Path {
            Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2))
        }
        func glow(_ at: CGPoint, _ radius: Double, _ color: Color) {
            context.fill(disc(at, radius), with: .radialGradient(
                Gradient(colors: [color.opacity(0.8), color.opacity(0)]),
                center: at, startRadius: 0, endRadius: radius))
        }

        for dust in Self.dust {
            if let spot = point(dust) { context.fill(disc(spot.at, 0.7), with: .color(.white.opacity(0.3))) }
        }
        for galaxy in map.galaxies {
            if let spot = point(galaxy.center, radius: SkyMap.Landmark.radius) { glow(spot.at, spot.scale * SkyMap.Landmark.radius, .blue) }
        }
        for bubble in map.starbursts {
            if let spot = point(bubble.center, radius: SkyMap.Landmark.radius) { glow(spot.at, spot.scale * SkyMap.Landmark.radius, .teal) }
        }
        for day in map.sky.nebulae {
            if let center = map.nebulaCenter(of: day), let spot = point(center, radius: 0.6) {
                glow(spot.at, spot.scale * 0.6, .purple)
            }
        }
        for constellation in map.constellations {
            var path = Path()
            var joined = false
            for p in constellation.points {
                guard let spot = point(p, radius: 8) else { joined = false; continue }
                if joined { path.addLine(to: spot.at) } else { path.move(to: spot.at) }
                joined = true
            }
            context.stroke(path, with: .color(.white.opacity(0.35)), lineWidth: 1)
        }
        // Where the coming stars will go.
        for p in map.upcoming {
            if let spot = point(p) { context.stroke(disc(spot.at, 2.5), with: .color(.white.opacity(0.4)), lineWidth: 0.8) }
        }
        for day in days {
            guard let position = map.position(of: day), let spot = point(position) else { continue }
            if bursts.contains(day) {
                glow(spot.at, max(spot.scale * 0.45, 7), .orange)
                context.fill(disc(spot.at, 3), with: .color(.white))
            } else {
                let radius = min(max(spot.scale * 0.08, 2), 5)
                glow(spot.at, radius * 2.5, .yellow)
                context.fill(disc(spot.at, radius), with: .color(.white))
            }
        }
    }
}
