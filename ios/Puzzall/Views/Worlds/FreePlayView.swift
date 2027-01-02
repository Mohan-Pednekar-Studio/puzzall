import PuzzallKit
import SwiftUI

/// Free play at the top of Worlds: one row of planets to swipe along, strung on an orbit, so it
/// adds a hand's height to the page however many puzzle types there are. *All puzzles* opens the
/// full page (`FreePlayView`). Swiping the row and opening either is navigation: no haptic.
struct FreePlayShelf: View {
    var search = PuzzleCatalogueSearch("")
    @Environment(ProgressStore.self) private var store
    @Environment(\.adaptiveNavigation) private var navigation
    @State private var choosing: PuzzleKind?
    @ScaledMetric(relativeTo: .footnote) private var tile: CGFloat = 88
    @ScaledMetric(relativeTo: .subheadline) private var planet = KindCard.planetSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Side by side where they fit; at large text sizes, one above the other.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    SectionTitle(text: "Free Play").lineLimit(1).fixedSize()
                    Spacer(minLength: 0)
                    if search.isEmpty { allLink }
                }
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle(text: "Free Play")
                    if search.isEmpty { allLink }
                }
            }
            if !search.isEmpty {
                let matching = FreePlayView.matchingKinds(internalPreview: store.allowsInternalPuzzlePreview, search: search)
                let plain = matching.filter { !$0.isBranded }
                let named = matching.filter(\.isBranded)
                if !plain.isEmpty { searchGrid(plain) }
                if !named.isEmpty {
                    Text("Named puzzles").font(.headline)
                    Text("Creator and brand credits in puzzle details.")
                        .font(.caption).foregroundStyle(.white.opacity(0.6))
                    searchGrid(named)
                }
            } else if navigation.hasColumns {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 86), spacing: 8)], spacing: 12) {
                    ForEach(FreePlayView.plain(internalPreview: store.allowsInternalPuzzlePreview)) { kind in
                        KindCard(kind: kind, solved: store.stats(for: kind).solved, id: "free-play-shelf") { choosing = kind }
                    }
                }
            } else {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 4) {
                        ForEach(FreePlayView.plain(internalPreview: store.allowsInternalPuzzlePreview)) { kind in
                            KindCard(kind: kind, solved: store.stats(for: kind).solved, id: "free-play-shelf") { choosing = kind }
                                .frame(width: tile)
                        }
                    }
                    .background(alignment: .top) {
                        Capsule().fill(.white.opacity(0.16)).frame(height: 1.5).padding(.top, KindCard.margin + planet / 2)
                    }
                    .padding(.horizontal, 20)
                }
                .scrollIndicators(.hidden)
                // The row runs to the edges of the screen, past the page's margins.
                .padding(.horizontal, -20)
            }
        }
        .newGameSheet($choosing)
    }

    private func searchGrid(_ kinds: [PuzzleKind]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 86), spacing: 8)], spacing: 12) {
            ForEach(kinds) { kind in
                KindCard(kind: kind, solved: store.stats(for: kind).solved, id: "free-play-shelf") { choosing = kind }
            }
        }
    }

    private var allLink: some View {
        NavigationLink {
            FreePlayView()
        } label: {
            HStack(spacing: 4) {
                Text("All \((store.allowsInternalPuzzlePreview ? PuzzleKind.internalSoloKindsV1 : PuzzleKind.releasedKindsV1).count) puzzles").font(.subheadline.weight(.semibold))
                Image(systemName: "chevron.right").font(.caption.weight(.bold))
            }
            .lineLimit(1)
            .foregroundStyle(.white.opacity(0.75))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("worlds-free-play")
    }
}

/// Free play in full, opened from Atlas: every puzzle type as a planet, three to a row. Tapping
/// a planet picks a difficulty for a fresh, generated puzzle, or carries on an unfinished one.
struct FreePlayView: View {
    /// Types known by a generic name.
    static func plain(internalPreview: Bool) -> [PuzzleKind] { (internalPreview ? PuzzleKind.internalSoloKindsV1 : PuzzleKind.releasedKindsV1).filter { !$0.isBranded } }
    /// Types sold under a brand name sit apart, each with a credit to its creator and brand.
    static let branded = PuzzleKind.releasedKindsV1.filter(\.isBranded)

    static func matchingKinds(internalPreview: Bool, search: PuzzleCatalogueSearch) -> [PuzzleKind] {
        let candidates = plain(internalPreview: internalPreview) + branded
        return candidates.filter { kind in
            search.matches([kind.displayName, "Free Play"] + (kind.isBranded ? ["Named puzzles"] : []))
        }
    }

    @Environment(ProgressStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.adaptiveNavigation) private var navigation
    @State private var choosing: PuzzleKind?
    @State private var query = ""

    var body: some View {
        let search = PuzzleCatalogueSearch(query)
        let matching = Self.matchingKinds(internalPreview: store.allowsInternalPuzzlePreview, search: search)
        let plain = matching.filter { !$0.isBranded }
        let branded = matching.filter(\.isBranded)
        TabScreen(title: "Free Play") {
            PuzzleSearchField(query: $query)
            if matching.isEmpty { PuzzleSearchEmpty() }
            if !plain.isEmpty { grid(plain) }
            if !branded.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Named puzzles").font(.headline)
                    Text("Creator and brand credits in puzzle details.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 12)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                grid(branded)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .newGameSheet($choosing)
    }

    private func grid(_ kinds: [PuzzleKind]) -> some View {
        let columns = navigation.hasColumns ? [GridItem(.adaptive(minimum: 110), spacing: 8)]
            : tileColumns(compact: 3, regular: 5, sizeClass: sizeClass, typeSize: typeSize, spacing: 8)
        return LazyVGrid(columns: columns, spacing: 14) {
            ForEach(kinds) { kind in
                // Opening the difficulty sheet is navigation; the haptic comes when a game starts.
                KindCard(kind: kind, solved: store.stats(for: kind).solved, id: "free-play") { choosing = kind }
            }
        }
    }
}

private extension View {
    /// The difficulty sheet for the chosen planet, which starts the game.
    func newGameSheet(_ choosing: Binding<PuzzleKind?>) -> some View { modifier(NewGameSheetHost(choosing: choosing)) }
}

private struct NewGameSheetHost: ViewModifier {
    @Binding var choosing: PuzzleKind?
    @Environment(\.playGame) private var play
    @State private var selectedRoute: GameRoute?

    func body(content: Content) -> some View {
        content.sheet(item: $choosing, onDismiss: {
            if let route = selectedRoute {
                selectedRoute = nil
                play(route)
            }
        }) { kind in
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
    }
}

/// A puzzle type as a planet floating in space, with no card around it, so types never look like
/// the pack postcards on Worlds.
private struct KindCard: View {
    let kind: PuzzleKind
    let solved: Int
    /// Tells the shelf's planets from the full page's.
    let id: String
    let action: () -> Void
    static let planetSize: CGFloat = 42
    /// The space above and below the planet.
    static let margin: CGFloat = 6
    @ScaledMetric(relativeTo: .subheadline) private var planet = KindCard.planetSize

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                PlanetBadge(kind: kind, size: planet)
                    .padding(.vertical, Self.margin)
                Text(kind.displayName)
                    .font(.footnote.weight(.bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.8)
                Text(solved > 0 ? "\(solved) solved" : kind.planetName)
                    .font(.caption2)
                    .foregroundStyle(solved > 0 ? .white.opacity(0.6) : kind.color)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(kind.displayName), \(kind.planetName)\(solved > 0 ? ", \(solved) solved" : "")")
        .accessibilityIdentifier("\(id)-\(kind.rawValue)")
    }
}

/// Collection search is a visible local control, never a navigation tab.
struct PuzzleSearchField: View {
    @Binding var query: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Search puzzles", text: $query)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityLabel("Search puzzles")
                .accessibilityIdentifier("catalogue-search")
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focused)
                .onSubmit { focused = false }
            if !query.isEmpty {
                Button {
                    query = ""
                    focused = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
                .accessibilityIdentifier("catalogue-search-clear")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, query.isEmpty ? 12 : 0)
        .frame(minHeight: 44)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.panelStroke))
    }
}

struct PuzzleSearchEmpty: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.title2)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("No matching puzzles").font(.headline)
            Text("Try another name or clear the search.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("catalogue-search-empty")
    }
}
