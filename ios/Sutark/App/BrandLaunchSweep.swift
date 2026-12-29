import PuzzleCore
import SwiftUI

// The presentation uses real measured views, not a second puzzle selection.
// Frames are in global coordinates until the overlay converts them to its own.
enum BrandLaunchPart: Hashable {
    case mark, wordmark, title, titleHindi, ring, middle, planet(Int)
    var isSource: Bool { self == .mark || self == .wordmark }
}

enum BrandLaunchArt: Equatable {
    case planet(PuzzleKind), locked, emblem(Difficulty, glow: Double, locked: Bool)
}

struct BrandLaunchPiece: Equatable {
    let frame: CGRect
    var art: BrandLaunchArt? = nil
}

private struct BrandLaunchGeometryKey: PreferenceKey {
    static let defaultValue: [BrandLaunchPart: BrandLaunchPiece] = [:]
    static func reduce(value: inout [BrandLaunchPart: BrandLaunchPiece], nextValue: () -> [BrandLaunchPart: BrandLaunchPiece]) {
        value.merge(nextValue(), uniquingKeysWith: { _, next in next })
    }
}

private struct BrandLaunchReportingKey: EnvironmentKey { static let defaultValue = false }
private struct BrandLaunchDestinationKey: EnvironmentKey { static let defaultValue = false }
private struct BrandLaunchDestinationOpacityKey: EnvironmentKey { static let defaultValue = 1.0 }

extension EnvironmentValues {
    fileprivate var brandLaunchReporting: Bool {
        get { self[BrandLaunchReportingKey.self] }
        set { self[BrandLaunchReportingKey.self] = newValue }
    }
    var brandLaunchDestination: Bool {
        get { self[BrandLaunchDestinationKey.self] }
        set { self[BrandLaunchDestinationKey.self] = newValue }
    }
    fileprivate var brandLaunchDestinationOpacity: Double {
        get { self[BrandLaunchDestinationOpacityKey.self] }
        set { self[BrandLaunchDestinationOpacityKey.self] = newValue }
    }
}

private struct BrandLaunchFrame: ViewModifier {
    let part: BrandLaunchPart
    let art: BrandLaunchArt?
    let enabled: Bool
    @Environment(\.brandLaunchReporting) private var reporting
    @Environment(\.brandLaunchDestination) private var destination
    @Environment(\.brandLaunchDestinationOpacity) private var destinationOpacity

    func body(content: Content) -> some View {
        if enabled && reporting && (part.isSource || destination) {
            content
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: BrandLaunchGeometryKey.self,
                                               value: [part: BrandLaunchPiece(frame: proxy.frame(in: .global), art: art)])
                    }
                }
                .opacity(part.isSource ? 1 : destinationOpacity)
        } else {
            content
        }
    }
}

extension View {
    func brandLaunchFrame(_ part: BrandLaunchPart, art: BrandLaunchArt? = nil, enabled: Bool = true) -> some View {
        modifier(BrandLaunchFrame(part: part, art: art, enabled: enabled))
    }
}

/// The authored lettering layers share a 1200×629 transparent canvas.
/// Use the same tight crops in the header and in motion, so the actual
/// letterforms, not their transparent padding, determine the layout.
enum BrandTitleScript: CaseIterable, Hashable {
    case roman, hindi

    var asset: String { self == .roman ? "BrandWordmarkRoman" : "BrandWordmarkHindi" }
    var crop: CGRect {
        switch self {
        case .roman: CGRect(x: 25, y: 17, width: 1145, height: 324)
        case .hindi: CGRect(x: 263, y: 314, width: 491, height: 218)
        }
    }
    var target: BrandLaunchPart { self == .roman ? .title : .titleHindi }
    var aspect: CGFloat { crop.width / crop.height }

    static func showsHindi(in locale: Locale) -> Bool {
        locale.region?.identifier == "IN"
    }

    func sourceFrame(in canvas: CGRect) -> CGRect {
        let scale = min(canvas.width / 1200, canvas.height / 629)
        let x = canvas.midX - 600 * scale
        let y = canvas.midY - 314.5 * scale
        return CGRect(x: x + crop.minX * scale, y: y + crop.minY * scale,
                      width: crop.width * scale, height: crop.height * scale)
    }
}

struct BrandTitleGlyph: View {
    let script: BrandTitleScript

    var body: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width / script.crop.width, proxy.size.height / script.crop.height)
            Color.clear.overlay(alignment: .topLeading) {
                Image(script.asset)
                    .resizable()
                    .frame(width: 1200 * scale, height: 629 * scale)
                    .offset(x: -script.crop.minX * scale, y: -script.crop.minY * scale)
            }
            .clipped()
        }
        .aspectRatio(script.aspect, contentMode: .fit)
        .allowsHitTesting(false)
    }
}

/// Only the Today title is branded; the original full lockup stays on the splash.
/// The trailing streak/tutorial controls get their normal space first.
struct BrandScreenTitle: View {
    @Environment(\.locale) private var locale
    let title: String

    var body: some View {
        Group {
            if BrandTitleScript.showsHindi(in: locale) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 9) {
                        glyph(.roman, height: 36)
                        glyph(.hindi, height: 27)
                    }
                    .fixedSize()
                    glyph(.roman, height: 36).fixedSize()
                    compactRoman
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    glyph(.roman, height: 36).fixedSize()
                    compactRoman
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityIdentifier("today-brand-wordmark")
        .accessibilityAddTraits(.isHeader)
    }

    private var compactRoman: some View {
        BrandTitleGlyph(script: .roman)
            .brandLaunchFrame(.title)
            .frame(maxWidth: BrandTitleScript.roman.aspect * 36, maxHeight: 36, alignment: .leading)
    }

    private func glyph(_ script: BrandTitleScript, height: CGFloat) -> some View {
        BrandTitleGlyph(script: script)
            .frame(width: script.aspect * height, height: height)
            .brandLaunchFrame(script.target)
    }
}

/// Fixed one-shot presentation; no game state writes and no synthetic slate.
struct BrandOrbitSweep {
    static let holdDuration = 0.28
    static let duration = 1.62
    static let fallbackDuration = 0.25

    // From the exact constellation: five blue stars circle the centre,
    // two dissolve, and the original gold star forms the difficulty body.
    static let roles: [Int] = [4, 0, 3, -1, 2, -2, 1, 5]

    let pieces: [BrandLaunchPart: BrandLaunchPiece]

    init?(pieces: [BrandLaunchPart: BrandLaunchPiece], viewport: CGRect) {
        let necessary: [BrandLaunchPart] = [.mark, .wordmark, .title, .ring, .middle] + (0..<5).map { .planet($0) }
        guard !viewport.isEmpty, necessary.allSatisfy({ part in
            Self.validFrame(pieces[part]?.frame, viewport: viewport)
        }), let middle = pieces[.middle]?.art, case .emblem = middle,
              (0..<5).allSatisfy({ index in
                  guard let art = pieces[.planet(index)]?.art else { return false }
                  switch art {
                  case .planet, .locked: return true
                  default: return false
                  }
              }) else { return nil }
        // Hindi is optional and must be an actual visible chosen header layer.
        let includesHindi = Self.validFrame(pieces[.titleHindi]?.frame, viewport: viewport)
        self.pieces = pieces.filter { necessary.contains($0.key) || ($0.key == .titleHindi && includesHindi) }
    }

    static func validFrame(_ frame: CGRect?, viewport: CGRect) -> Bool {
        guard let frame else { return false }
        return !frame.isEmpty && !frame.isInfinite && !frame.isNull
            && frame.minX.isFinite && frame.minY.isFinite && frame.width.isFinite && frame.height.isFinite
            && viewport.insetBy(dx: -2, dy: -2).contains(frame)
    }

    func frame(_ part: BrandLaunchPart) -> CGRect { pieces[part]?.frame ?? .zero }

    static func point(from: CGPoint, to: CGPoint, progress: Double, arc: CGFloat = 0) -> CGPoint {
        let t = CGFloat(BrandRevealMotion.smooth(progress))
        return CGPoint(x: from.x + (to.x - from.x) * t,
                       y: from.y + (to.y - from.y) * t - arc * sin(t * .pi))
    }

    static func lerp(_ a: CGFloat, _ b: CGFloat, _ t: Double) -> CGFloat {
        a + (b - a) * CGFloat(BrandRevealMotion.smooth(t))
    }
}

/// Owns the local launch only. Mount the actual navigation tree once the save
/// opens, behind the brand, so the real orbit can prepare during the reveal. Never wait for puzzle
/// preparation, force a route, or expose playable controls during the sweep.
/// If Today is not the landing screen or cannot fit the orbit, fade normally.
struct BrandLaunchHost<Content: View>: View {
    let ready: Bool
    let onFinished: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var introFinished = false
    @State private var finished = false
    @State private var notified = false
    @State private var started = false
    @State private var pieces: [BrandLaunchPart: BrandLaunchPiece] = [:]
    @State private var viewport: CGRect = .zero
    @State private var sweep: BrandOrbitSweep?
    @State private var progress = 0.0
    @State private var logoOpacity = 1.0
    @State private var backgroundOpacity = 1.0
    @State private var destinationOpacity = 1.0

    init(ready: Bool, onFinished: @escaping () -> Void = {}, @ViewBuilder content: @escaping () -> Content) {
        self.ready = ready
        self.onFinished = onFinished
        self.content = content
    }

    private var canStart: Bool { ready && introFinished && scenePhase == .active && !finished }

    var body: some View {
        ZStack {
            if ready {
                content()
                    .environment(\.brandLaunchDestinationOpacity, destinationOpacity)
                    .allowsHitTesting(finished)
                    .disabled(!finished)
                    .accessibilityHidden(!finished)
            }
            if !finished {
                Color("LaunchBackground").opacity(backgroundOpacity).ignoresSafeArea()
                BrandLoadingView(milestone: ready ? .ready : .openingLocal,
                                 status: ready ? "Saved game opened" : "Opening saved game…",
                                 waiting: !ready) { introFinished = true }
                    .opacity(logoOpacity)
                    .accessibilityHidden(started)
                if let sweep {
                    BrandSweepArtwork(sweep: sweep, progress: progress)
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                }
            }
        }
        .environment(\.brandLaunchReporting, !finished)
        .onPreferenceChange(BrandLaunchGeometryKey.self) { latest in
            // A route, day, entitlement, or layout change can invalidate the
            // measured destination mid-sweep. Never land on stale art.
            if let sweep, (sweep.pieces[.titleHindi] == nil
                && BrandOrbitSweep.validFrame(latest[.titleHindi]?.frame, viewport: viewport)
                || sweep.pieces.contains(where: { part, piece in
                guard !part.isSource else { return false }
                guard let next = latest[part], next.art == piece.art else { return true }
                return abs(next.frame.midX - piece.frame.midX) > 2
                    || abs(next.frame.midY - piece.frame.midY) > 2
                    || abs(next.frame.width - piece.frame.width) > 2
                    || abs(next.frame.height - piece.frame.height) > 2
            })) { complete() }
            pieces = latest
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { next in
            if started && next != viewport { complete() }
            viewport = next
        }
        .task(id: canStart) {
            guard canStart, !started else { return }
            if reduceMotion { complete(); return }
            do {
                try await Task.sleep(for: .seconds(BrandOrbitSweep.holdDuration))
                guard !Task.isCancelled, canStart else { return }
                started = true
                sweep = BrandOrbitSweep(pieces: pieces, viewport: viewport)
                if sweep != nil {
                    // Only hide measured destination art when it has a corresponding
                    // moving piece; the actual labels and all other UI fade in normally.
                    destinationOpacity = 0
                    // Commit a real initial matched frame before animating the
                    // newly mounted Animatable view; avoid an insertion at p=1.
                    try await Task.sleep(for: .milliseconds(34))
                    guard !Task.isCancelled, !finished, scenePhase == .active else { return }
                    withAnimation(.easeOut(duration: 0.18)) { logoOpacity = 0 }
                    withAnimation(.easeInOut(duration: 1.0).delay(0.12)) { backgroundOpacity = 0 }
                    withAnimation(.linear(duration: BrandOrbitSweep.duration)) { progress = 1 }
                    withAnimation(.easeInOut(duration: 0.28).delay(BrandOrbitSweep.duration - 0.28)) {
                        destinationOpacity = 1
                    }
                    try await Task.sleep(for: .seconds(BrandOrbitSweep.duration))
                } else {
                    withAnimation(.easeInOut(duration: BrandOrbitSweep.fallbackDuration)) {
                        logoOpacity = 0
                        backgroundOpacity = 0
                    }
                    try await Task.sleep(for: .seconds(BrandOrbitSweep.fallbackDuration))
                }
                guard !Task.isCancelled else { return }
                complete()
            } catch { /* A new active presentation rechecks the gate. */ }
        }
        .onChange(of: reduceMotion) { _, value in if value && ready && introFinished { complete() } }
        .onChange(of: scenePhase) { _, value in
            if value != .active && started { complete() }
            if value == .active { notifyFinishedIfActive() }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }

    private func complete() {
        guard !finished else { return }
        // No late animation can leave any actual target hidden.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            destinationOpacity = 1
            finished = true
            sweep = nil
        }
        notifyFinishedIfActive()
    }

    private func notifyFinishedIfActive() {
        guard finished, !notified, scenePhase == .active else { return }
        notified = true
        onFinished()
    }
}

/// One continuous travel, from the approved original strokes into the exact
/// on-screen destination. The real views replace the decorative copies at rest.
private struct BrandSweepArtwork: View, Animatable {
    let sweep: BrandOrbitSweep
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            let local: (CGPoint) -> CGPoint = { CGPoint(x: $0.x - origin.x, y: $0.y - origin.y) }
            let mark = sweep.frame(.mark)
            let startWord = sweep.frame(.wordmark)
            let ring = sweep.frame(.ring)
            let t = BrandRevealMotion.smooth(progress)
            let artBlend = BrandRevealMotion.interval(progress, from: 0.38, to: 0.83)
            let finishFade = 1 - BrandRevealMotion.interval(progress, from: 0.83, to: 1)
            let nodes = BrandConstellation.nodes
            let positions = nodes.indices.map { index -> CGPoint in
                let from = markPoint(nodes[index].center, mark)
                let role = BrandOrbitSweep.roles[index]
                let target = role == 5 ? sweep.frame(.middle) : role >= 0 ? sweep.frame(.planet(role)) : ring
                let center = CGPoint(x: target.midX, y: target.midY)
                return local(BrandOrbitSweep.point(from: from, to: center, progress: progress,
                                                   arc: role < 0 ? -24 : CGFloat(index % 2 == 0 ? 38 : 20)))
            }
            ZStack {
                // Original constellation strokes travel with the stars and
                // soften into the actual five-part orbit.
                Path { path in
                    let pairs = [(0,1),(0,2),(2,3),(3,5),(5,6),(6,4),(3,4),(1,7)]
                    for (a,b) in pairs {
                        path.move(to: positions[a]); path.addLine(to: positions[b])
                    }
                }
                .stroke(Color(red: 0.65, green: 0.85, blue: 1), style: StrokeStyle(lineWidth: max(1, mark.width * 22 / 1024 * CGFloat(1-t)), lineCap: .round))
                .opacity((1 - BrandRevealMotion.interval(progress, from: 0.12, to: 0.72)) * 0.85)
                Path { path in
                    let center = local(CGPoint(x:ring.midX,y:ring.midY))
                    for index in 0..<5 {
                        let middle = DailyOrbit.angle(index)
                        let reach = Double.pi / 5 * 0.93
                        let points = stride(from: -1.0, through: 1.0, by: 0.05).map { a in
                            CGPoint(x: center.x + ring.width / 2 * cos(middle + reach*a),
                                    y: center.y + ring.height / 2 * sin(middle + reach*a))
                        }
                        path.addLines(points)
                    }
                }
                .stroke(.white.opacity(0.25), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .opacity(BrandRevealMotion.interval(progress, from: 0.28, to: 0.78) * finishFade)

                ForEach(nodes.indices, id: \.self) { index in
                    let node = nodes[index]
                    let role = BrandOrbitSweep.roles[index]
                    let part: BrandLaunchPart = role == 5 ? .middle : .planet(role)
                    let target = sweep.frame(part)
                    let diameter = BrandOrbitSweep.lerp(node.radius * mark.width / 512,
                                                        role < 0 ? 0 : min(target.width, target.height), progress)
                    ZStack {
                        BrandConstellation.star(center: CGPoint(x: diameter/2, y: diameter/2), radius: diameter/2)
                            .fill(node.gold ? Color(red:1,green:0.83,blue:0.44) : Color(red:0.77,green:0.94,blue:1))
                            .shadow(color: node.gold ? .yellow.opacity(0.55) : .cyan.opacity(0.5), radius: 8)
                            .opacity(role < 0 ? 1-t : 1-artBlend)
                        if let art = sweep.pieces[part]?.art, role >= 0 {
                            movingArt(art, size: diameter).opacity(artBlend)
                        }
                    }
                    .frame(width: diameter, height: diameter)
                    .position(positions[index])
                    .opacity(finishFade)
                }

                // Fade the non-title strokes at their original location.
                // Each authored script then follows a separate arc to its
                // own measured destination; an absent script fades away.
                ZStack {
                    Image("BrandWordmarkAccents").resizable().scaledToFit()
                    Image("BrandWordmarkDescriptor").resizable().scaledToFit()
                }
                .frame(width: startWord.width, height: startWord.height)
                .position(local(CGPoint(x: startWord.midX, y: startWord.midY)))
                .opacity(1 - BrandRevealMotion.interval(progress, from: 0.05, to: 0.35))

                ForEach(BrandTitleScript.allCases, id: \.self) { script in
                    let start = script.sourceFrame(in: startWord)
                    let hasTarget = sweep.pieces[script.target] != nil
                    let end = hasTarget ? sweep.frame(script.target)
                        : start.offsetBy(dx: 28, dy: -22)
                    let travel = script == .roman ? progress
                        : BrandRevealMotion.clamp((progress - 0.12) / 0.88)
                    BrandTitleGlyph(script: script)
                        .frame(width: BrandOrbitSweep.lerp(start.width, end.width, travel),
                               height: BrandOrbitSweep.lerp(start.height, end.height, travel))
                        .position(local(BrandOrbitSweep.point(
                            from: CGPoint(x: start.midX, y: start.midY),
                            to: CGPoint(x: end.midX, y: end.midY),
                            progress: travel, arc: script == .roman ? 18 : -25)))
                        .opacity(hasTarget ? finishFade
                            : 1 - BrandRevealMotion.interval(progress, from: 0.16, to: 0.72))
                }
            }
            .opacity(BrandRevealMotion.interval(progress, from: 0, to: 0.10))
        }
    }

    private func markPoint(_ point: CGPoint, _ frame: CGRect) -> CGPoint {
        CGPoint(x: frame.minX + point.x * frame.width / 1024, y: frame.minY + point.y * frame.height / 1024)
    }

    @ViewBuilder private func movingArt(_ art: BrandLaunchArt, size: CGFloat) -> some View {
        switch art {
        case .planet(let kind): PlanetDot(kind: kind, size: size)
        case .locked:
            Circle().fill(Theme.space.opacity(0.6))
                .overlay(Circle().strokeBorder(.white.opacity(0.28), style: StrokeStyle(lineWidth: 1.5, dash: [4,4])))
        case .emblem(let difficulty, let glow, let locked):
            LevelBody(level: difficulty, size: size, glow: glow).opacity(locked ? 0.45 : 1)
        }
    }
}
