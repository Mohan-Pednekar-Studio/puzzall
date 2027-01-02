import PuzzallKit
import SwiftUI

/// Atlas as the player's own collection: what's unfinished, what they've discovered, the themed
/// collections, and what is still out there. Odyssey discovers; Atlas revisits and plays.
///
/// Haptics: browsing, and opening a sheet or the frontier, is navigation. Resuming or starting
/// a puzzle is a `confirm` (through `playGame`).
struct AtlasView: View {
    var catalog: PackCatalog = .bundled
    var openProfile: () -> Void = {}
    @Environment(ProgressStore.self) private var store
    @Environment(\.playGame) private var play
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.shoulderHUD) private var shoulderHUD
    @Environment(\.adaptiveNavigation) private var navigation
    @State private var query = ""
    @State private var choosing: PuzzleKind?
    @State private var openPack: PuzzlePack?
    @State private var selectedRoute: GameRoute?
    /// The frontier was asked for from a sheet, so it opens once that sheet has closed.
    @State private var wantsFrontier = false

    private var total: Int { OdysseyDiscovery.catalogue.count }

    private var families: [PuzzleKind] {
        let all = store.allowsInternalPuzzlePreview ? PuzzleKind.internalSoloKindsV1 : PuzzleKind.releasedKindsV1
        return all.filter { store.isDiscovered($0) }
    }

    var body: some View {
        let count = store.discoveredCount
        let search = PuzzleCatalogueSearch(query)
        let matchingFamilies = families.filter { kind in
            search.matches([kind.displayName, "Discovered"] + (kind.isBranded ? ["Named puzzles"] : []))
        }
        // Search only existing visible Resume rows, including a legitimate
        // saved board whose family is no longer discoverable.
        let matchingGames = store.atlasResumeGames.filter {
            search.matches([$0.puzzle.kind.displayName, $0.puzzle.difficulty.displayName, "Resume"])
        }
        let hasCollections = catalog.regions.contains { !matchingPacks(in: $0, search: search).isEmpty }
        TabScreen(reservesNativeResumeAccessory: true) {
            TabHeader(title: "Atlas") {
                if !shoulderHUD {
                    Label("\(count)/\(total)", systemImage: "scope")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.white.opacity(0.75))
                        .accessibilityLabel("\(count) of \(total) puzzles discovered")
                        .accessibilityIdentifier("atlas-progress-count")
                }
                RootHeaderButton.profile(openProfile)
            }

            PuzzleSearchField(query: $query)
            if search.isEmpty { progressCard(count) }
            let hasPersonal = !matchingFamilies.isEmpty || !matchingGames.isEmpty
            if !search.isEmpty && !hasPersonal && !hasCollections {
                PuzzleSearchEmpty()
            } else if !search.isEmpty && !hasPersonal {
                collections(search)
            } else if !search.isEmpty && !hasCollections {
                VStack(alignment: .leading, spacing: 16) {
                    resume(matchingGames)
                    discovered(matchingFamilies, searching: !search.isEmpty)
                }
            } else {
                AdaptivePair {
                    VStack(alignment: .leading, spacing: 16) {
                        resume(matchingGames)
                        discovered(matchingFamilies, searching: !search.isEmpty)
                    }
                } trailing: {
                    VStack(alignment: .leading, spacing: 16) {
                        if hasCollections { collections(search) }
                        // Uncharted content is never included in search results,
                        // even if the player guesses a hidden family's name.
                        if search.isEmpty { undiscovered }
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .shoulderReadout(ShoulderReadout(text: "\(count)/\(total)", symbol: "scope",
                                         label: "\(count) of \(total) puzzles discovered"))
        .sheet(item: $choosing, onDismiss: playSelected) { kind in
            NewGameSheet(kind: kind) { difficulty in
                selectedRoute = .new(kind, difficulty)
                choosing = nil
            } resume: { id in
                selectedRoute = .resume(id)
                choosing = nil
            }
            .presentationDetents([.fraction(0.72), .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(.ultraThinMaterial)
        }
        .sheet(item: $openPack, onDismiss: {
            if wantsFrontier {
                wantsFrontier = false
                store.frontierRequest += 1
            } else {
                playSelected()
            }
        }) { pack in
            PackSheet(pack: pack, discover: {
                wantsFrontier = true
                openPack = nil
            }) { level in
                selectedRoute = .pack(level.ref)
                openPack = nil
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationBackground(.ultraThinMaterial)
        }
    }

    private func playSelected() {
        if let route = selectedRoute {
            selectedRoute = nil
            play(route)
        }
    }

    private func progressCard(_ count: Int) -> some View {
        let ready = store.chartedDestinations.count
        return Panel(tint: Theme.hint) {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(count) of \(total) puzzles discovered")
                    .font(.headline)
                    .accessibilityIdentifier("atlas-discovered-count")
                ProgressView(value: Double(count), total: Double(total))
                    .tint(Theme.hint)
                if count < total {
                    Button {
                        store.frontierRequest += 1
                    } label: {
                        Label(ready > 0 ? "\(ready) ready to discover" : "See what's next in Odyssey",
                              systemImage: "scope")
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("atlas-open-frontier")
                } else {
                    Label("Every puzzle discovered", systemImage: "rosette")
                        .font(.subheadline.weight(.semibold))
                }
            }
        }
    }

    @ViewBuilder
    private func resume(_ games: [GameSession]) -> some View {
        if !games.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: "Resume")
                ForEach(games, id: \.puzzle.id) { session in
                    Button { play(.resume(session.puzzle.id)) } label: {
                        HStack(spacing: 12) {
                            PlanetDot(kind: session.puzzle.kind, size: 34)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(session.puzzle.kind.displayName).font(.subheadline.weight(.semibold))
                                Text(session.puzzle.difficulty.displayName)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.65))
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "play.fill")
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("atlas-resume-\(session.puzzle.kind.rawValue)")
                }
            }
        }
    }

    @ViewBuilder
    private func discovered(_ kinds: [PuzzleKind], searching: Bool) -> some View {
        if !kinds.isEmpty {
            let plain = kinds.filter { !$0.isBranded }
            let branded = kinds.filter(\.isBranded)
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: "Discovered")
                if !plain.isEmpty { familyGrid(plain, eager: searching) }
                if !branded.isEmpty {
                    Text("Named puzzles").font(.headline)
                    Text("Creator and brand credits in puzzle details.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                    familyGrid(branded, eager: searching)
                }
            }
        }
    }

    @ViewBuilder
    private func familyGrid(_ kinds: [PuzzleKind], eager: Bool) -> some View {
        let columns = tileColumns(compact: 2, regular: 3, sizeClass: navigation.hasColumns ? .compact : sizeClass,
                                  typeSize: typeSize, spacing: 10)
        if eager {
            // Filtered results are small. Build the actual cards immediately
            // rather than retaining a lazy grid's transient keyboard/scroll
            // viewport while its content shrinks or changes under the field.
            let width = max(1, columns.count)
            VStack(spacing: 10) {
                ForEach(Array(stride(from: 0, to: kinds.count, by: width)), id: \.self) { start in
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(0..<width, id: \.self) { column in
                            let index = start + column
                            if kinds.indices.contains(index) {
                                familyCard(kinds[index])
                            } else {
                                Color.clear.frame(maxWidth: .infinity).frame(height: 1)
                                    .accessibilityHidden(true).allowsHitTesting(false)
                            }
                        }
                    }
                }
            }
        } else {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(kinds) { kind in familyCard(kind) }
            }
        }
    }

    /// A discovered family with its mastery: a filled dot for each difficulty cleared and a ring
    /// for each still to clear, with the count in words.
    private func familyCard(_ kind: PuzzleKind) -> some View {
        let bands = Difficulty.allCases
        let cleared = store.clearedDifficulties[kind] ?? []
        let done = bands.filter(cleared.contains).count
        return Button { choosing = kind } label: {
            VStack(spacing: 6) {
                PlanetBadge(kind: kind, size: 40)
                Text(kind.displayName)
                    .font(.footnote.weight(.bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.8)
                HStack(spacing: 4) {
                    ForEach(bands, id: \.self) { band in
                        Image(systemName: cleared.contains(band) ? "circle.fill" : "circle")
                            .font(.system(size: 8))
                            .foregroundStyle(kind.color)
                    }
                }
                Text("\(done) of \(bands.count) mastered")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.65))
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .cosmicCard(kind.color, radius: 14, emphasis: 0.8)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(kind.displayName), \(done) of \(bands.count) difficulties mastered")
        .accessibilityIdentifier("free-play-shelf-\(kind.rawValue)")
    }

    private func matchingPacks(in region: PackRegion, search: PuzzleCatalogueSearch) -> [PuzzlePack] {
        catalog.packs(in: region).filter { pack in
            // Only the displayed collection/region name, not its hidden
            // stage kinds, undiscovered level names, seed or lock target.
            search.matches([store.activeWorldCollection(pack, catalog: catalog).name, region.name, "Collections"])
        }
    }

    private func collections(_ search: PuzzleCatalogueSearch) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: "Collections")
                .accessibilityIdentifier("explore-worlds-heading")
            ForEach(catalog.regions) { region in
                let packs = matchingPacks(in: region, search: search)
                if !packs.isEmpty {
                    Text(region.name)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.top, 4)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(packs) { pack in collectionRow(store.activeWorldCollection(pack, catalog: catalog), base: pack) }
                }
            }
        }
    }

    private func collectionRow(_ active: PuzzlePack, base: PuzzlePack) -> some View {
        let solved = min(store.solvedLevels(in: active.id).count, active.levels.count)
        let next = store.nextLevel(in: active)
        var needed: PuzzleKind?
        if let next, !store.isDiscovered(next.kind), !store.hasStartedWorldLevel(next.ref) { needed = next.kind }
        let subtitle: String
        if let needed {
            subtitle = "Discover \(needed.displayName) to continue"
        } else {
            subtitle = "\(solved) of \(active.levels.count) solved"
        }
        let symbol: String
        if needed != nil {
            symbol = "lock.fill"
        } else {
            symbol = solved == active.levels.count ? "rosette" : "chevron.right"
        }
        return Button { openPack = base } label: {
            HStack(spacing: 10) {
                Text(active.emblem)
                VStack(alignment: .leading, spacing: 1) {
                    Text(active.name).font(.subheadline.weight(.semibold))
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                }
                Spacer(minLength: 0)
                Image(systemName: symbol)
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("pack-\(base.id)")
    }

    @ViewBuilder
    private var undiscovered: some View {
        let waiting = OdysseyDiscovery.destinations.filter { !store.discoveredKinds.contains($0.kind) }
        if !waiting.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: "Undiscovered")
                LazyVGrid(columns: tileColumns(compact: 3, regular: 4, sizeClass: navigation.hasColumns ? .compact : sizeClass,
                                               typeSize: typeSize, spacing: 8), spacing: 10) {
                    ForEach(waiting) { destination in silhouette(destination) }
                }
            }
        }
    }

    private func silhouette(_ destination: OdysseyDiscovery.Destination) -> some View {
        let state = store.discoveryState(destination)
        let name = state == .hidden ? "Unknown" : destination.kind.displayName
        let status = state == .charted ? "Ready" : state == .hidden ? "No route yet" : destination.ring.name
        return Button {
            store.frontierRequest += 1
        } label: {
            VStack(spacing: 4) {
                Image(systemName: state == .hidden ? "questionmark" : destination.kind.symbol)
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(width: 40, height: 40)
                    .background(.white.opacity(0.08), in: Circle())
                    .overlay(Circle().strokeBorder(state == .charted ? destination.kind.color : .white.opacity(0.15),
                                                   lineWidth: state == .charted ? 2 : 1))
                Text(name)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(status)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(name), undiscovered, \(status)")
        .accessibilityHint("Opens the discovery frontier")
        .accessibilityIdentifier("atlas-undiscovered-\(destination.kind.rawValue)")
    }
}
