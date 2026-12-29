import PuzzleCore
import SwiftUI

/// The discovery frontier: the home worlds at the centre, five rings of destinations around
/// them, and the routes between. The chart is a picture; the list under it is how a player acts.
///
/// Haptics: opening and reading the frontier is navigation. Starting a discovery puzzle is a
/// `confirm` (through `playGame`); solving it is an `unlock` (in `GameModel.commit`).
struct DiscoveryFrontierView: View {
    /// Starts the free puzzle once the sheet has closed.
    let explore: (PackLevelRef) -> Void
    @Environment(ProgressStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Discovery frontier")
                        .font(.system(.title, design: .rounded, weight: .heavy))
                        .accessibilityAddTraits(.isHeader)
                    Text("\(store.discoveredCount) of \(OdysseyDiscovery.catalogue.count) puzzles discovered · \(store.discoveryMarks) mastery marks")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                        .accessibilityIdentifier("frontier-progress")
                    Text("Each difficulty you clear in a discovered puzzle earns a mark. A discovery's first puzzle is free.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.top, 24)
                .padding(.trailing, 44)

                FrontierChart()
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 420)
                    .frame(maxWidth: .infinity)

                ForEach(OdysseyDiscovery.Ring.allCases) { ring in
                    ringSection(ring)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .overlay(alignment: .topTrailing) { SheetCloseButton() }
    }

    private func ringSection(_ ring: OdysseyDiscovery.Ring) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: ring.name)
            ForEach(OdysseyDiscovery.destinations.filter { $0.ring == ring }) { destination in
                row(destination)
            }
        }
    }

    private func row(_ destination: OdysseyDiscovery.Destination) -> some View {
        let state = store.discoveryState(destination)
        let kind = destination.kind
        return HStack(spacing: 12) {
            if state == .hidden {
                Image(systemName: "questionmark.circle.dashed")
                    .font(.title2)
                    .frame(width: 34)
                    .foregroundStyle(.white.opacity(0.45))
            } else {
                PlanetDot(kind: kind, size: 34)
                    .saturation(state == .locked ? 0 : 1)
                    .opacity(state == .locked ? 0.6 : 1)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(state == .hidden ? "Unknown signal" : kind.displayName)
                    .font(.subheadline.weight(.semibold))
                Text(detail(destination, state))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            switch state {
            case .charted:
                Button("Explore") { explore(store.discoveryRef(for: kind)) }
                    .buttonStyle(.borderedProminent)
                    .tint(kind.color)
                    .accessibilityLabel("Explore \(kind.displayName), free")
                    .accessibilityIdentifier("frontier-explore-\(kind.rawValue)")
            case .discovered:
                Image(systemName: "checkmark.seal.fill").foregroundStyle(.mint)
                    .accessibilityLabel("Discovered")
            case .locked:
                Image(systemName: "lock.fill").foregroundStyle(.white.opacity(0.5))
                    .accessibilityLabel("Not charted yet")
            case .hidden:
                EmptyView()
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("frontier-\(kind.rawValue)")
    }

    private func detail(_ destination: OdysseyDiscovery.Destination, _ state: OdysseyDiscovery.State) -> String {
        let routes = destination.routes.map(\.displayName).joined(separator: " or ")
        switch state {
        case .discovered: return "In your Atlas"
        case .charted: return "Free \(destination.band.displayName) puzzle"
        case .hidden: return "No route charted yet"
        case .locked:
            var needs: [String] = []
            let marks = store.discoveryMarks
            if marks < destination.ring.requiredMarks {
                let missing = destination.ring.requiredMarks - marks
                needs.append("\(missing) more mastery mark\(missing == 1 ? "" : "s")")
            }
            if let depth = destination.ring.requiredDepth {
                let have = OdysseyDiscovery.families(clearedAtLeast: depth.difficulty, discovered: store.discoveredKinds,
                                                     cleared: store.clearedDifficulties)
                if have < depth.families {
                    needs.append("\(depth.difficulty.displayName) cleared in \(depth.families - have) more")
                }
            }
            return "From \(routes). Needs \(needs.joined(separator: " and "))."
        }
    }
}

/// Rings, routes and worlds. Decorative: every fact in it is also in the list.
private struct FrontierChart: View {
    @Environment(ProgressStore.self) private var store

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let dot = max(16, side * 0.065)
            let reach = (side - dot) / 2
            let discovered = store.discoveredKinds
            ZStack {
                ForEach(OdysseyDiscovery.Ring.allCases) { ring in
                    let diameter = reach * 2 * CGFloat(0.36 + 0.16 * Double(ring.rawValue))
                    Circle()
                        .stroke(.white.opacity(0.08), lineWidth: 1)
                        .frame(width: diameter, height: diameter)
                }
                ForEach(OdysseyDiscovery.destinations) { destination in
                    ForEach(destination.routes, id: \.self) { route in
                        Path { path in
                            path.move(to: point(route, side: side, reach: reach))
                            path.addLine(to: point(destination.kind, side: side, reach: reach))
                        }
                        .stroke(.white.opacity(discovered.contains(route) ? 0.35 : 0.08), lineWidth: 1)
                    }
                }
                ForEach(OdysseyDiscovery.catalogue) { kind in
                    world(kind, size: dot)
                        .position(point(kind, side: side, reach: reach))
                }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityHidden(true)
    }

    private func point(_ kind: PuzzleKind, side: CGFloat, reach: CGFloat) -> CGPoint {
        let position = OdysseyDiscovery.chartPosition(of: kind)
        return CGPoint(x: side / 2 + reach * CGFloat(position.x), y: side / 2 + reach * CGFloat(position.y))
    }

    @ViewBuilder
    private func world(_ kind: PuzzleKind, size: CGFloat) -> some View {
        let state = OdysseyDiscovery.destination(for: kind).map { store.discoveryState($0) } ?? .discovered
        switch state {
        case .discovered:
            PlanetDot(kind: kind, size: size)
        case .charted:
            Circle().fill(Theme.space)
                .overlay(Circle().stroke(kind.color, lineWidth: 3))
                .frame(width: size, height: size)
                .shadow(color: kind.color, radius: 6)
        case .locked:
            Circle().fill(.white.opacity(0.3)).frame(width: size * 0.7, height: size * 0.7)
        case .hidden:
            Circle().fill(.white.opacity(0.12)).frame(width: size * 0.45, height: size * 0.45)
        }
    }
}
