import SwiftUI

/// Only the real save pipeline advances these milestones. They are authored
/// reveals of the approved constellation, not an estimated elapsed percentage.
enum BrandLoadMilestone: CaseIterable, Equatable {
    case openingLocal, localOpened, sessionChecked, authoritativeFetched, reconciled, ready

    var reveal: Double {
        switch self {
        case .openingLocal: 0.10
        case .localOpened: 0.24
        case .sessionChecked: 0.44
        case .authoritativeFetched: 0.66
        case .reconciled: 0.83
        case .ready: 1
        }
    }

    /// A bounded completion transition only after the real save is ready.
    static let finishDuration = 0.28
}

/// Smooth authored interpolation, applied only within an earned reveal range.
enum BrandRevealMotion {
    static let milestoneDuration = 0.24

    static func clamp(_ value: Double) -> Double { min(1, max(0, value)) }
    static func smooth(_ value: Double) -> Double {
        let t = clamp(value)
        return t * t * (3 - 2 * t)
    }
    static func interval(_ reveal: Double, from: Double, to: Double) -> Double {
        smooth((reveal - from) / (to - from))
    }
    static func word(_ reveal: Double) -> Double { interval(reveal, from: 0.73, to: 1) }
    static func finalMark(_ reveal: Double) -> Double { interval(reveal, from: 0.96, to: 1) }
    static func node(_ reveal: Double, at: Double) -> Double { interval(reveal, from: at, to: min(1, at + 0.08)) }
    static func nonreadyTarget(previous: Double, earned: Double) -> Double {
        // Keep confirmed milestones monotonic for this account generation.
        // If true readiness has been withdrawn, no non-ready frame can stay at 1.
        min(BrandLoadMilestone.reconciled.reveal, max(clamp(earned), clamp(previous)))
    }
}

/// One shared native lockup, driven by actual readiness events. No timer
/// estimates the progress. The only elapsed-time effect while waiting is a
/// restrained decorative glow; the earned path does not move.
struct BrandLoadingView: View {
    let milestone: BrandLoadMilestone
    let status: String
    let waiting: Bool
    var initialReveal: Double = 0
    var onFinished: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reveal = 0.0
    @State private var visible = false
    @State private var finishID: UUID?
    @State private var didFinish = false

    var body: some View {
        GeometryReader { proxy in
            // The approved vertical lockup uses the original constellation
            // above the wider decorative dual-script wordmark. Reserve status room
            // in compact heights without stretching either piece.
            let wordmarkWidth = min(435, proxy.size.width * 0.85, proxy.size.height * 0.70)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !waiting || reduceMotion)) { context in
                    let pulse = waiting && !reduceMotion
                        ? (sin(context.date.timeIntervalSinceReferenceDate * .pi / 1.2) + 1) / 2 : 0
                    BrandLockup(reveal: reveal, glow: pulse, wordmarkWidth: wordmarkWidth)
                        .frame(width: wordmarkWidth)
                        .transaction { if reduceMotion { $0.animation = nil; $0.disablesAnimations = true } }
                }
                Text(status)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.76))
                    .multilineTextAlignment(.center)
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
            reveal = min(milestone.reveal, max(0, initialReveal))
            update(milestone)
        }
        .onChange(of: milestone) { _, next in update(next) }
        .onChange(of: reduceMotion) { _, _ in update(milestone) }
        .onDisappear {
            visible = false
            finishID = nil // any completion belonging to this presentation is stale
        }
    }

    private func update(_ stage: BrandLoadMilestone) {
        guard visible else { return }
        if stage != .ready {
            didFinish = false
            finishID = nil
            let target = BrandRevealMotion.nonreadyTarget(previous: reveal, earned: stage.reveal)
            if reduceMotion { reveal = target }
            else if target != reveal {
                // SwiftUI retargets this animatable value from its current presentation,
                // not from an artificial elapsed-time estimate.
                withAnimation(.timingCurve(0.20, 0.65, 0.30, 1, duration: BrandRevealMotion.milestoneDuration)) { reveal = target }
            }
            return
        }
        guard !didFinish else { return }
        if reduceMotion {
            reveal = 1
            finishID = nil
            finish()
            return
        }
        guard finishID == nil else { return }
        if reveal >= 1 { finish(); return }
        let expected = UUID()
        finishID = expected
        withAnimation(.timingCurve(0.18, 0.68, 0.30, 1, duration: BrandLoadMilestone.finishDuration), completionCriteria: .logicallyComplete) {
            reveal = 1
        } completion: {
            guard visible, finishID == expected else { return }
            finishID = nil
            finish()
        }
    }

    private func finish() {
        guard visible, !didFinish else { return }
        didFinish = true
        onFinished()
    }
}

/// The exact approved 1024-square Constellation Key vector geometry, drawn
/// in reveal order from the source animation reference. The wordmark is the
/// approved decorative SuTark and सुतर्क outlines, independent of the mark.
private struct BrandLockup: View, Animatable {
    var reveal: Double
    let glow: Double
    let wordmarkWidth: CGFloat
    var animatableData: Double {
        get { reveal }
        set { reveal = newValue }
    }

    var body: some View {
        let wordReveal = BrandRevealMotion.word(reveal)
        let finalBlend = BrandRevealMotion.finalMark(reveal)
        VStack(spacing: 0) {
            ZStack {
                BrandConstellation(reveal: reveal).opacity(1 - finalBlend)
                // Crossfade only within the final earned segment. Never snap
                // from the drawn geometry to the original gradient render.
                Image("BrandMark").resizable().scaledToFit().opacity(finalBlend)
            }
                .aspectRatio(1, contentMode: .fit)
                .frame(width: wordmarkWidth * 0.62)
                .shadow(color: Color(red: 0.41, green: 0.71, blue: 1).opacity(0.28 + glow * 0.12), radius: 12 + glow * 6)
            Image("BrandWordmark")
                .resizable()
                .scaledToFit()
                .frame(width: wordmarkWidth)
                .opacity(wordReveal)
                .offset(y: 4 * (1 - wordReveal))
                .padding(.top, -12)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("SuTark — सुतर्क — Logic Puzzles")
        .allowsHitTesting(false)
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
