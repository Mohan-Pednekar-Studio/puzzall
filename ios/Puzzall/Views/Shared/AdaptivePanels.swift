import PuzzleCore
import SwiftUI

enum AdaptiveNavigation: Equatable {
    case bottom, columns, wide

    /// A board sits beside its controls: only in a window that is wider than it is tall.
    var isSide: Bool { self == .wide }
    /// Cards and lists pair into two columns, in portrait tablets too.
    var hasColumns: Bool { self != .bottom }
}

private struct AdaptiveNavigationKey: EnvironmentKey {
    static let defaultValue: AdaptiveNavigation = .bottom
}

extension EnvironmentValues {
    var adaptiveNavigation: AdaptiveNavigation {
        get { self[AdaptiveNavigationKey.self] }
        set { self[AdaptiveNavigationKey.self] = newValue }
    }
}

/// Same two children in both arrangements, so resizing does not rebuild their
/// state. Each child receives a finite width; the enclosing page owns scrolling.
struct AdaptivePair<Leading: View, Trailing: View>: View {
    @Environment(\.adaptiveNavigation) private var navigation
    let spacing: CGFloat
    let leading: () -> Leading
    let trailing: () -> Trailing

    init(spacing: CGFloat = 16, @ViewBuilder leading: @escaping () -> Leading, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.spacing = spacing
        self.leading = leading
        self.trailing = trailing
    }

    var body: some View {
        let layout = navigation.hasColumns ? AnyLayout(PaneLayout(navigation: navigation)) :
            AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
        layout {
            VStack(alignment: .leading, spacing: spacing) { leading() }
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: spacing) { trailing() }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct PaneLayout: Layout {
    let navigation: AdaptiveNavigation
    var daily: Bool = false

    private func widths(_ width: CGFloat) -> (CGFloat, CGFloat) {
        let panes = AdaptiveDisplayLayout.paneWidths(width: Double(width))
        return (CGFloat(panes.leading), CGFloat(panes.trailing))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 720
        guard subviews.count == (daily ? 3 : 2) else { return .zero }
        let (left, right) = widths(width)
        if daily {
            let picker = subviews[0].sizeThatFits(.init(width: right, height: nil)).height
            let orbit = subviews[1].sizeThatFits(.init(width: left, height: nil)).height
            let footer = subviews[2].sizeThatFits(.init(width: right, height: nil)).height
            return CGSize(width: width, height: max(orbit, picker + 16 + footer))
        }
        let a = subviews[0].sizeThatFits(.init(width: left, height: nil)).height
        let b = subviews[1].sizeThatFits(.init(width: right, height: nil)).height
        return CGSize(width: width, height: max(a, b))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == (daily ? 3 : 2) else { return }
        let (left, right) = widths(bounds.width)
        let trailing = bounds.minX + left + CGFloat(AdaptiveDisplayLayout.gutter)
        let leftProposal = ProposedViewSize(width: left, height: nil)
        let rightProposal = ProposedViewSize(width: right, height: nil)
        if daily {
            let picker = subviews[0].sizeThatFits(rightProposal).height
            subviews[0].place(at: CGPoint(x: trailing + right / 2, y: bounds.minY), anchor: .top, proposal: rightProposal)
            subviews[1].place(at: CGPoint(x: bounds.minX + left / 2, y: bounds.minY), anchor: .top, proposal: leftProposal)
            subviews[2].place(at: CGPoint(x: trailing + right / 2, y: bounds.minY + picker + 16), anchor: .top, proposal: rightProposal)
        } else {
            subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading, proposal: leftProposal)
            subviews[1].place(at: CGPoint(x: trailing, y: bounds.minY), anchor: .topLeading, proposal: rightProposal)
        }
    }
}

/// A game is one set of actual board and tool views, not a separate landscape
/// game. A finite proposal lets the board fit even on the short cover display.
/// In wide play the help/header remains above this layout; the same bottom
/// tools are anchored to the lower edge of the other pane.
struct PlayPanels: Layout {
    let wide: Bool
    let tablet: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 320
        let height = proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? width + 140
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let width = bounds.width, height = bounds.height
        if wide {
            let pair = AdaptiveDisplayLayout.paneWidths(width: Double(width), leadingFraction: tablet ? 0.60 : 0.5)
            let left = CGFloat(pair.leading), right = CGFloat(pair.trailing)
            let boardWidth = min(left, CGFloat(AdaptiveDisplayLayout.boardLimit(tablet: tablet)))
            let toolsWidth = min(right, 560)
            let boardProposal = ProposedViewSize(width: boardWidth, height: height)
            let toolProposal = ProposedViewSize(width: toolsWidth, height: height)
            subviews[0].place(at: CGPoint(x: bounds.minX + left / 2, y: bounds.midY), anchor: .center, proposal: boardProposal)
            subviews[1].place(at: CGPoint(x: bounds.maxX - right / 2, y: bounds.maxY), anchor: .bottom, proposal: toolProposal)
        } else {
            let toolProposal = ProposedViewSize(width: min(width, 560), height: nil)
            let tools = subviews[1].sizeThatFits(toolProposal)
            let available = max(1, height - tools.height - 12)
            let boardProposal = ProposedViewSize(width: min(width, CGFloat(AdaptiveDisplayLayout.boardLimit(tablet: tablet))), height: available)
            // Keep the board just below the title on portrait, and playing
            // controls reachable at the bottom, as on the existing iPhone UI.
            subviews[0].place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: boardProposal)
            subviews[1].place(at: CGPoint(x: bounds.midX, y: bounds.maxY), anchor: .bottom, proposal: toolProposal)
        }
    }
}
