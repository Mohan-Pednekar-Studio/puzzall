import PuzzleCore
import SwiftUI

/// Odyssey's landing page: orient the player, identify one useful next action,
/// then show other reachable discoveries. The full journey map is still one tap away.
/// All progression and admission remain in the existing discovery/store rules.
struct DiscoveryFrontierView: View {
    let openAtlas: () -> Void
    let openProfile: () -> Void
    let openMap: () -> Void
    let explore: (PackLevelRef) -> Void
    @Environment(ProgressStore.self) private var store
    @Environment(\.shoulderHUD) private var shoulderHUD
    @Environment(\.adaptiveNavigation) private var navigation
    @State private var showDetails = false

    var body: some View {
        let guide = OdysseyDiscovery.guidance(discovered: store.discoveredKinds, cleared: store.clearedDifficulties)
        let primary = guide.ready.first
        TabScreen(reservesNativeResumeAccessory: true) {
            VStack(alignment: .leading, spacing: 5) {
                Text("ODYSSEY").font(.caption.weight(.bold)).tracking(1.8).foregroundStyle(odysseyTint)
                TabHeader(title: store.journeyChapter.title) {
                    RootHeaderButton.profile(openProfile)
                }
                Text("Discover new puzzles as you explore.")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.75))
                if !shoulderHUD {
                    Text("\(guide.discoveredCount) of \(OdysseyDiscovery.catalogue.count) puzzles discovered")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.white.opacity(0.75))
                        .accessibilityIdentifier("frontier-progress")
                }
            }
            AdaptivePair {
                VStack(spacing: 8) {
                    FrontierChart()
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: navigation.hasColumns ? 360 : 250)
                        .frame(maxWidth: .infinity)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 15) { chartLegend(guide) }
                        VStack(alignment: .leading, spacing: 5) { chartLegend(guide) }
                    }
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
                }
            } trailing: {
                VStack(alignment: .leading, spacing: 12) {
                    nextAction(guide, primary: primary)
                    if let primary, guide.ready.count > 1 {
                        SectionTitle(text: "Other signals")
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 98), spacing: 8)], spacing: 8) {
                            ForEach(guide.ready.filter { $0.kind != primary.kind }) { destination in
                                Button { openDiscovery(destination) } label: {
                                    VStack(spacing: 5) {
                                        PlanetDot(kind: destination.kind, size: 34)
                                        Text(destination.kind.displayName)
                                            .font(.caption.weight(.semibold))
                                            .multilineTextAlignment(.center)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .padding(8)
                                    .frame(maxWidth: .infinity, minHeight: 68)
                                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(PressableStyle())
                                .accessibilityLabel("Explore \(destination.kind.displayName), free")
                                .accessibilityIdentifier("frontier-explore-\(destination.kind.rawValue)")
                            }
                        }
                    } else if guide.ready.isEmpty, let ring = guide.nextRing {
                        SectionTitle(text: "\(guide.nextLocked.count) \(ring.name.lowercased()) discoveries")
                        Text(guide.nextLocked.map { $0.kind.displayName }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.white.opacity(0.65))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !guide.complete { cosmosButton }
                    DisclosureGroup("Full frontier", isExpanded: $showDetails) {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(OdysseyDiscovery.Ring.allCases) { ring in
                                ringSection(ring)
                            }
                        }
                        .padding(.top, 8)
                    }
                    .font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("frontier-details")
                }
            }
        }
        .shoulderReadout(ShoulderReadout(text: "\(guide.discoveredCount)/\(OdysseyDiscovery.catalogue.count)", symbol: "scope",
                                         label: "\(guide.discoveredCount) of \(OdysseyDiscovery.catalogue.count) puzzles discovered", identifier: "frontier-progress"))
    }

    @ViewBuilder
    private func chartLegend(_ guide: OdysseyDiscovery.Guidance) -> some View {
        Label("Discovered", systemImage: "circle.fill").foregroundStyle(odysseyTint)
        if !guide.ready.isEmpty { Label("Ready", systemImage: "circle.circle").foregroundStyle(Theme.hint) }
        if !guide.complete { Label("Locked", systemImage: "lock.circle").foregroundStyle(.white.opacity(0.75)) }
    }

    @ViewBuilder
    private func nextAction(_ guide: OdysseyDiscovery.Guidance, primary: OdysseyDiscovery.Destination?) -> some View {
        if let primary {
            Panel(tint: primary.kind.color) {
                VStack(alignment: .leading, spacing: 12) {
                    eyebrow("NEXT DISCOVERY")
                    HStack(spacing: 12) {
                        PlanetDot(kind: primary.kind, size: 44)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(primary.kind.displayName).font(.title2.bold())
                            Text("\(primary.band.displayName) · Free discovery puzzle")
                                .font(.caption).foregroundStyle(.white.opacity(0.75))
                        }
                    }
                    journeyAction("Explore \(primary.kind.displayName)", symbol: "chevron.right",
                                  id: "frontier-explore-\(primary.kind.rawValue)") {
                        openDiscovery(primary)
                    }
                    if guide.ready.count > 1 {
                        Text("\(guide.ready.count - 1) other discoveries ready")
                            .font(.caption).foregroundStyle(.white.opacity(0.65))
                    }
                }
            }
        } else if let ring = guide.nextRing {
            Panel(tint: odysseyTint) {
                VStack(alignment: .leading, spacing: 10) {
                    eyebrow("NEXT MILESTONE")
                    Text("Unlock \(ring.name)").font(.title2.bold())
                    if guide.missingMarks > 0 {
                        Text("Clear \(guide.missingMarks) new difficulty level\(guide.missingMarks == 1 ? "" : "s") in your Atlas.")
                            .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    }
                    ProgressView(value: Double(min(guide.marks, ring.requiredMarks)), total: Double(ring.requiredMarks))
                        .tint(odysseyTint)
                        .accessibilityLabel("Mastery marks")
                        .accessibilityValue("\(min(guide.marks, ring.requiredMarks)) of \(ring.requiredMarks)")
                    Text("\(min(guide.marks, ring.requiredMarks)) / \(ring.requiredMarks) mastery marks")
                        .font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.75))
                    if let depth = ring.requiredDepth, guide.missingDepth > 0 {
                        Text("Clear \(depth.difficulty.displayName) or harder in \(guide.missingDepth) more puzzle type\(guide.missingDepth == 1 ? "" : "s").")
                            .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    }
                    journeyAction("Practice in Atlas", symbol: "chevron.right", id: "frontier-practice-atlas", action: openAtlas)
                }
            }
        } else if guide.complete {
            Panel(tint: Theme.hint) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Every puzzle discovered", systemImage: "rosette").font(.title2.bold())
                    Text("Every puzzle type is in your Atlas. Keep exploring for new worlds and relics.")
                        .font(.subheadline).foregroundStyle(.white.opacity(0.75))
                    journeyAction("Continue cosmos journey", symbol: "chevron.right", id: "odyssey-cosmos-map", action: openMap)
                }
            }
        } else {
            Panel(tint: odysseyTint) {
                Text("Explore your discovered puzzles to chart new routes.")
                    .font(.subheadline)
                journeyAction("Practice in Atlas", symbol: "chevron.right", id: "frontier-practice-atlas", action: openAtlas)
            }
        }
    }

    private func eyebrow(_ text: String) -> some View {
        Text(text).font(.caption.weight(.bold)).tracking(1).foregroundStyle(odysseyTint)
    }

    private func journeyAction(_ title: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Spacer(minLength: 0)
                Text(title).font(.subheadline.weight(.bold)).multilineTextAlignment(.center)
                Spacer(minLength: 0)
                Image(systemName: symbol).font(.caption.weight(.bold))
            }
            .padding(.horizontal, 14).frame(minHeight: 48)
            .foregroundStyle(Theme.space)
            .background(odysseyTint, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier(id)
    }

    private var cosmosButton: some View {
        Button(action: openMap) {
            HStack(spacing: 12) {
                Image(systemName: "location.north.line").font(.title2).foregroundStyle(odysseyTint)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Cosmos journey").font(.headline)
                    Text("Explore planets and landing sites").font(.caption)
                        .foregroundStyle(.white.opacity(0.70))
                    let cosmos = store.expeditionCosmos
                    Text("\(store.expeditionSitesSolved(in: cosmos)) of \(cosmos.totalSites) sites explored")
                        .font(.caption2.monospacedDigit()).foregroundStyle(.white.opacity(0.65))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption)
            }
            .padding(12).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("odyssey-cosmos-map")
    }

    private func openDiscovery(_ destination: OdysseyDiscovery.Destination) {
        guard store.discoveryState(destination) == .charted else { return }
        explore(store.discoveryRef(for: destination.kind))
    }

    private func ringSection(_ ring: OdysseyDiscovery.Ring) -> some View {
        let destinations = OdysseyDiscovery.destinations.filter { $0.ring == ring }
        let visible = destinations.filter { store.discoveryState($0) != .hidden }
        return VStack(alignment: .leading, spacing: 6) {
            SectionTitle(text: ring.name)
            ForEach(visible) { destination in row(destination) }
            if visible.count < destinations.count {
                Text("\(destinations.count - visible.count) uncharted signal\(destinations.count - visible.count == 1 ? "" : "s")")
                    .font(.caption).foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    private func row(_ destination: OdysseyDiscovery.Destination) -> some View {
        let state = store.discoveryState(destination)
        let kind = destination.kind
        return HStack(spacing: 10) {
            PlanetDot(kind: kind, size: 30)
                .saturation(state == .locked ? 0 : 1)
                .opacity(state == .locked ? 0.6 : 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.displayName).font(.subheadline.weight(.semibold))
                Text(detail(destination, state)).font(.caption)
                    .foregroundStyle(.white.opacity(0.70))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            switch state {
            case .charted:
                Button("Explore") { openDiscovery(destination) }
                    .buttonStyle(.borderedProminent).tint(kind.color)
                    .accessibilityLabel("Explore \(kind.displayName), free")
                    .accessibilityIdentifier("frontier-detail-explore-\(kind.rawValue)")
            case .discovered: Image(systemName: "checkmark.seal.fill").foregroundStyle(.mint).accessibilityLabel("Discovered")
            case .locked: Image(systemName: "lock.fill").foregroundStyle(.white.opacity(0.5)).accessibilityLabel("Locked")
            case .hidden: EmptyView()
            }
        }
        .padding(8).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("frontier-\(kind.rawValue)")
    }

    private func detail(_ destination: OdysseyDiscovery.Destination, _ state: OdysseyDiscovery.State) -> String {
        switch state {
        case .discovered: return "In your Atlas"
        case .charted: return "Free \(destination.band.displayName) puzzle"
        case .hidden: return "No route charted yet"
        case .locked:
            var needs: [String] = []
            let missing = max(0, destination.ring.requiredMarks - store.discoveryMarks)
            if missing > 0 { needs.append("\(missing) more mastery mark\(missing == 1 ? "" : "s")") }
            if let depth = destination.ring.requiredDepth {
                let have = OdysseyDiscovery.families(clearedAtLeast: depth.difficulty, discovered: store.discoveredKinds,
                                                     cleared: store.clearedDifficulties)
                if have < depth.families { needs.append("\(depth.difficulty.displayName) or harder in \(depth.families - have) more puzzle types") }
            }
            return "Needs " + needs.joined(separator: " and ") + "."
        }
    }
}

/// Rings, routes and worlds. Decorative: every fact in it is also in the list.
private struct FrontierChart: View {
    @Environment(ProgressStore.self) private var store

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let dot = max(16, side * 0.085)
            let discovered = store.discoveredKinds
            let guide = OdysseyDiscovery.guidance(discovered: discovered, cleared: store.clearedDifficulties)
            let charted = OdysseyDiscovery.destinations.filter {
                let state = store.discoveryState($0)
                return state == .discovered || state == .charted
            }.map(\.ring.rawValue).max() ?? 0
            let focus = max(charted, guide.nextRing?.rawValue ?? 0)
            let outer = min(OdysseyDiscovery.Ring.allCases.count - 1, focus + 1)
            let reach = (side - dot) / 2 / CGFloat(0.36 + 0.16 * Double(outer))
            let visible = OdysseyDiscovery.destinations.filter { $0.ring.rawValue <= outer }
            let kinds = OdysseyDiscovery.starters + visible.map(\.kind)
            ZStack {
                ForEach(OdysseyDiscovery.Ring.allCases.filter { $0.rawValue <= outer }) { ring in
                    let diameter = reach * 2 * CGFloat(0.36 + 0.16 * Double(ring.rawValue))
                    Circle()
                        .stroke(.white.opacity(0.08), lineWidth: 1)
                        .frame(width: diameter, height: diameter)
                }
                ForEach(visible) { destination in
                    ForEach(destination.routes.filter { kinds.contains($0) }, id: \.self) { route in
                        Path { path in
                            path.move(to: point(route, side: side, reach: reach))
                            path.addLine(to: point(destination.kind, side: side, reach: reach))
                        }
                        .stroke(.white.opacity(discovered.contains(route) ? 0.35 : 0.08), lineWidth: 1)
                    }
                }
                ForEach(kinds) { kind in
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
            PlanetDot(kind: kind, size: size)
                .overlay(Circle().stroke(kind.color, lineWidth: 1.5).padding(-2))
                .shadow(color: kind.color, radius: 4)
        case .locked:
            Circle().fill(Theme.space).overlay(Circle().strokeBorder(.white.opacity(0.32)))
                .overlay(Image(systemName: "lock.fill").font(.system(size: size * 0.42)).foregroundStyle(.white.opacity(0.55)))
                .frame(width: size, height: size)
        case .hidden:
            Circle().fill(.white.opacity(0.12)).frame(width: size * 0.45, height: size * 0.45)
        }
    }
}
