import SwiftUI

/// Actual save/authority readiness, not an animation progress estimate.
enum BrandLoadMilestone: CaseIterable, Equatable {
    case openingLocal, localOpened, sessionChecked, authoritativeFetched, reconciled, ready
}

/// A deterministic decorative intro. Its clock is separate from game loading:
/// only a confirmed ready event can speed up the unfinished part or enter play.
struct BrandIntroMotion {
    static let nominalDuration = 2.60
    static let acceleratedDuration = 0.38
    private(set) var from = 0.0
    private(set) var startedAt: Double
    private(set) var duration: Double
    private(set) var accelerated = false

    init(now: Double) { startedAt = now; duration = Self.nominalDuration }
    func remaining(at now: Double) -> Double { max(0, startedAt + duration - now) }
    func progress(at now: Double) -> Double {
        guard duration > 0 else { return 1 }
        let t = BrandRevealMotion.clamp((now - startedAt) / duration)
        let m = BrandRevealMotion.clamp(duration / (Self.nominalDuration * max(1e-9, 1 - from)))
        let fraction = accelerated ? ((m - 2) * t * t * t + (3 - 2 * m) * t * t + m * t) : t
        return BrandRevealMotion.clamp(from + (1 - from) * fraction)
    }
    mutating func accelerate(at now: Double) {
        // Preserve the current visible frame and never extend the original end.
        // An already-near finish continues normally instead of replaying.
        guard remaining(at: now) > Self.acceleratedDuration else { return }
        from = progress(at: now)
        startedAt = now
        duration = Self.acceleratedDuration
        accelerated = true
    }

    static func canEnter(ready: Bool, introComplete: Bool, visible: Bool,
                         active: Bool, alreadyFinished: Bool) -> Bool {
        ready && introComplete && visible && active && !alreadyFinished
    }
}

enum BrandRevealMotion {
    static func clamp(_ value: Double) -> Double { min(1, max(0, value)) }
    static func smooth(_ value: Double) -> Double {
        let t = clamp(value)
        return t * t * (3 - 2 * t)
    }
    static func interval(_ reveal: Double, from: Double, to: Double) -> Double {
        smooth((reveal - from) / (to - from))
    }
    static func constellation(_ reveal: Double) -> Double { interval(reveal, from: 0, to: 0.47) }
    static func roman(_ reveal: Double) -> Double { interval(reveal, from: 0.43, to: 0.81) }
    static func hindi(_ reveal: Double) -> Double { interval(reveal, from: 0.74, to: 0.923) }
    static func descriptor(_ reveal: Double) -> Double { interval(reveal, from: 0.88, to: 1) }
    static func accents(_ reveal: Double) -> Double { interval(reveal, from: 0.90, to: 1) }
    static func finalMark(_ reveal: Double) -> Double { interval(reveal, from: 0.96, to: 1) }
    static func node(_ reveal: Double, at: Double) -> Double { interval(reveal, from: at, to: min(1, at + 0.08)) }
}

/// Loading status is always truthful. After the one-shot intro, a completed
/// logo holds with only a restrained pulse until the real save is ready.
struct BrandLoadingView: View {
    let milestone: BrandLoadMilestone
    let status: String
    let waiting: Bool
    var onFinished: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var motion: BrandIntroMotion?
    @State private var introCompleted = false
    @State private var readyConfirmed = false
    @State private var visible = false
    @State private var wakeID: UUID?
    @State private var wakeTask: Task<Void, Never>?
    @State private var didFinish = false

    private var uptime: Double { ProcessInfo.processInfo.systemUptime }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 1.2 * proxy.size.height
            let heightShare: CGFloat = wide
                ? (dynamicTypeSize.isAccessibilitySize ? 0.54 : 0.72)
                : (dynamicTypeSize.isAccessibilitySize ? 0.40 : 0.52)
            let widthShare: CGFloat = wide ? 0.43 : 0.72
            let wordmarkWidth = min(wide ? 420 : 380, proxy.size.width * widthShare, proxy.size.height * heightShare)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                TimelineView(.animation(minimumInterval: 1.0 / 60,
                                        paused: reduceMotion || scenePhase != .active || (introCompleted && !waiting))) { context in
                    let reveal = introCompleted || reduceMotion ? 1 : (motion?.progress(at: uptime) ?? 0)
                    let pulse = introCompleted && waiting && !reduceMotion
                        ? (sin(context.date.timeIntervalSinceReferenceDate * .pi / 1.2) + 1) / 2 : 0
                    BrandLockup(reveal: reveal, glow: pulse, wordmarkWidth: wordmarkWidth, wide: wide)
                        .frame(width: wordmarkWidth * (wide ? 1.96 : 1.04))
                }
                Text(status)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.76))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .accessibilityIdentifier("brand-save-status")
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color("LaunchBackground").ignoresSafeArea())
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("brand-loading")
        .onAppear {
            visible = true
            didFinish = false
            readyConfirmed = false
            introCompleted = reduceMotion
            motion = BrandIntroMotion(now: uptime)
            observe(milestone)
        }
        .onChange(of: milestone) { _, next in observe(next) }
        .onChange(of: reduceMotion) { _, _ in reconcile() }
        .onChange(of: scenePhase) { _, _ in reconcile() }
        .onDisappear {
            visible = false
            cancelWake()
        }
    }

    private func observe(_ stage: BrandLoadMilestone) {
        guard visible else { return }
        let ready = stage == .ready
        if ready, !readyConfirmed, !introCompleted, var current = motion {
            current.accelerate(at: uptime)
            motion = current
        }
        readyConfirmed = ready
        reconcile()
    }

    private func cancelWake() {
        wakeTask?.cancel()
        wakeTask = nil
        wakeID = nil
    }

    private func reconcile() {
        cancelWake()
        guard visible else { return }
        let now = uptime
        if reduceMotion || (motion?.remaining(at: now) ?? 0) <= 0 {
            introCompleted = true
        }
        // Stop scheduling while in the background. The monotonic timeline is
        // rechecked on resume; no stale task may complete another presentation.
        guard scenePhase == .active else { return }
        if introCompleted {
            finishIfReady()
            return
        }
        guard let motion else { return }
        let id = UUID()
        wakeID = id
        let remaining = motion.remaining(at: now)
        wakeTask = Task { @MainActor in
            do { try await Task.sleep(nanoseconds: UInt64(ceil(remaining * 1_000_000_000))) }
            catch { return }
            guard !Task.isCancelled, visible, wakeID == id else { return }
            // Recheck monotonic time and actual readiness, never infer readiness
            // from the intro deadline.
            reconcile()
        }
    }

    private func finishIfReady() {
        guard BrandIntroMotion.canEnter(ready: readyConfirmed, introComplete: introCompleted,
                                       visible: visible, active: scenePhase == .active,
                                       alreadyFinished: didFinish) else { return }
        didFinish = true
        onFinished()
    }
}

/// The exact original constellation is drawn first. The separate authored
/// script layers share one canvas, so the final wordmark never shifts or scales.
private struct BrandLockup: View {
    let reveal: Double
    let glow: Double
    let wordmarkWidth: CGFloat
    let wide: Bool

    var body: some View {
        Group {
            if wide {
                HStack(spacing: -wordmarkWidth * 0.08) {
                    // Transparent mark padding biases its optical center up
                    // and the group right. Align the actual glyphs instead.
                    mark.offset(y: wordmarkWidth * 0.046)
                    lettering
                }
                .offset(x: -wordmarkWidth * 0.075)
            } else {
                VStack(spacing: 0) {
                    mark
                    // Optical axis of the Hindi/name descriptor is 42% of the
                    // approved alpha canvas, excluding the right comet flourish.
                    lettering.padding(.top, -wordmarkWidth * 0.10)
                        .offset(x: wordmarkWidth * 0.08)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("SuTark — सुतर्क — Logic Puzzles")
        .allowsHitTesting(false)
    }

    private var mark: some View {
        let constellationReveal = BrandRevealMotion.constellation(reveal)
        let finalBlend = BrandRevealMotion.finalMark(constellationReveal)
        return ZStack {
            BrandConstellation(reveal: constellationReveal).opacity(1 - finalBlend)
            Image("BrandMark").resizable().scaledToFit().opacity(finalBlend)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(width: wordmarkWidth * 1.04)
        .shadow(color: Color(red: 0.41, green: 0.71, blue: 1).opacity(0.28 + glow * 0.12),
                radius: 12 + glow * 6)
    }

    private var lettering: some View {
        ZStack {
            if reveal >= 1 {
                // Exact complete approved alpha image. The preceding layer
                // composite matches this to one color level, with no jump.
                Image("BrandWordmark").resizable().scaledToFit()
            } else {
                BrandSweepLayer(name: "BrandWordmarkRoman", progress: BrandRevealMotion.roman(reveal), highlight: true)
                BrandSweepLayer(name: "BrandWordmarkHindi", progress: BrandRevealMotion.hindi(reveal),
                                startFraction: 0.17, endFraction: 0.69, highlight: true)
                BrandSweepLayer(name: "BrandWordmarkAccents", progress: BrandRevealMotion.accents(reveal), highlight: true)
                BrandSweepLayer(name: "BrandWordmarkDescriptor", progress: BrandRevealMotion.descriptor(reveal))
            }
        }
        .aspectRatio(1200.0 / 629.0, contentMode: .fit)
        .frame(width: wordmarkWidth)
        .shadow(color: Color(red: 0.38, green: 0.71, blue: 1).opacity(glow * 0.18), radius: 8 + glow * 5)
    }
}

/// A feathered directional path across the actual lettering, with a narrow
/// travelling highlight constrained to the letter alpha. No single global fade.
private struct BrandSweepLayer: View {
    let name: String
    let progress: Double
    var startFraction: Double = 0
    var endFraction: Double = 1
    var highlight = false

    var body: some View {
        ZStack {
            Image(name).resizable().scaledToFit()
                .mask { BrandSweepMask(progress: progress, startFraction: startFraction, endFraction: endFraction) }
            if highlight && progress > 0 && progress < 1 {
                Image(name).renderingMode(.template).resizable().scaledToFit()
                    .foregroundStyle(.white)
                    .mask { BrandSweepMask(progress: progress, startFraction: startFraction,
                                           endFraction: endFraction, light: true) }
                    .opacity(0.30 * sin(progress * .pi))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct BrandSweepMask: View {
    let progress: Double
    let startFraction: Double
    let endFraction: Double
    var light = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let feather = max(6, width * 0.095)
            let t = CGFloat(BrandRevealMotion.clamp(progress))
            let edge = width * (CGFloat(startFraction) + (CGFloat(endFraction - startFraction) * t)) - feather * (1 - t)
            ZStack(alignment: .leading) {
                if light {
                    LinearGradient(colors: [.clear, .white, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: feather)
                        .offset(x: edge - feather * 0.1)
                } else {
                    Color.white.frame(width: max(0, min(width, edge)))
                    LinearGradient(colors: [.white, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: feather)
                        .offset(x: edge)
                }
            }
            .frame(width: width, height: proxy.size.height, alignment: .leading)
            .clipped()
        }
    }
}

private struct BrandConstellation: View {
    let reveal: Double

    private struct Edge {
        let start: CGPoint
        let end: CGPoint
        var control: CGPoint? = nil
        let from: Double
        let to: Double
        var width: CGFloat = 22
    }

    private struct Node {
        let center: CGPoint
        let radius: CGFloat
        let at: Double
        var gold = false
    }

    private static let edges: [Edge] = [
        .init(start: .init(x: 240, y: 282), end: .init(x: 566, y: 282), from: 0.10, to: 0.24),
        .init(start: .init(x: 240, y: 282), end: .init(x: 240, y: 737), from: 0.21, to: 0.39),
        .init(start: .init(x: 240, y: 737), end: .init(x: 466, y: 737), from: 0.34, to: 0.48),
        .init(start: .init(x: 466, y: 737), end: .init(x: 466, y: 506), from: 0.44, to: 0.56),
        .init(start: .init(x: 466, y: 506), end: .init(x: 746, y: 506), from: 0.52, to: 0.65),
        .init(start: .init(x: 746, y: 506), end: .init(x: 746, y: 737), from: 0.61, to: 0.75),
        .init(start: .init(x: 466, y: 737), end: .init(x: 746, y: 737), from: 0.71, to: 0.83),
        .init(start: .init(x: 566, y: 282), end: .init(x: 796, y: 191), control: .init(x: 678, y: 158),
              from: 0.85, to: 0.96, width: 17),
    ]

    private static let nodes: [Node] = [
        .init(center: .init(x: 240, y: 282), radius: 67, at: 0.015),
        .init(center: .init(x: 566, y: 282), radius: 58, at: 0.21),
        .init(center: .init(x: 240, y: 737), radius: 58, at: 0.36),
        .init(center: .init(x: 466, y: 737), radius: 58, at: 0.47),
        .init(center: .init(x: 746, y: 737), radius: 58, at: 0.72),
        .init(center: .init(x: 466, y: 506), radius: 58, at: 0.55),
        .init(center: .init(x: 746, y: 506), radius: 58, at: 0.64),
        .init(center: .init(x: 796, y: 191), radius: 57, at: 0.94, gold: true),
    ]

    var body: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width, proxy.size.height) / 1024
            let at: (CGPoint) -> CGPoint = { point in
                CGPoint(x: point.x * scale, y: point.y * scale)
            }
            ZStack {
                ForEach(Self.edges.indices, id: \.self) { index in
                    let edge = Self.edges[index]
                    let raw = BrandRevealMotion.clamp((reveal - edge.from) / (edge.to - edge.from))
                    let amount = BrandRevealMotion.smooth(raw)
                    Path { path in
                        path.move(to: at(edge.start))
                        if let control = edge.control { path.addQuadCurve(to: at(edge.end), control: at(control)) }
                        else { path.addLine(to: at(edge.end)) }
                    }
                    .trimmedPath(from: 0, to: CGFloat(amount))
                    .stroke(LinearGradient(colors: [Color(red: 0.651, green: 0.922, blue: 1),
                                                    Color(red: 0.667, green: 0.643, blue: 1)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            style: StrokeStyle(lineWidth: edge.width * scale, lineCap: .round, lineJoin: .round))
                    .opacity(BrandRevealMotion.smooth(min(1, raw * 5)))
                }
                ForEach(Self.nodes.indices, id: \.self) { index in
                    let node = Self.nodes[index]
                    let amount = BrandRevealMotion.node(reveal, at: node.at)
                    let radius = node.radius * CGFloat(0.82 + 0.18 * amount) * scale
                    let colors: [Color] = node.gold
                        ? [Color(red: 1, green: 0.945, blue: 0.729), Color(red: 1, green: 0.788, blue: 0.337)]
                        : [.white, Color(red: 0.690, green: 0.929, blue: 1)]
                    star(center: at(node.center), radius: radius)
                        .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .opacity(amount)
                }
            }
        }
    }

    private func star(center: CGPoint, radius r: CGFloat) -> Path {
        let x = center.x, y = center.y, c = r * 0.23
        return Path { path in
            path.move(to: CGPoint(x: x, y: y - r))
            path.addQuadCurve(to: CGPoint(x: x + r, y: y), control: CGPoint(x: x + c, y: y - c))
            path.addQuadCurve(to: CGPoint(x: x, y: y + r), control: CGPoint(x: x + c, y: y + c))
            path.addQuadCurve(to: CGPoint(x: x - r, y: y), control: CGPoint(x: x - c, y: y + c))
            path.addQuadCurve(to: CGPoint(x: x, y: y - r), control: CGPoint(x: x - c, y: y - c))
            path.closeSubpath()
        }
    }
}
