import Foundation

// Odyssey discovers; Atlas revisits.
//
// A new player starts with a few varied puzzle families. Every other released family is a
// destination on the discovery frontier: a graph laid over rings of growing astronomical scale.
// A destination is charted once one of the families that leads to it is discovered and the
// player's own mastery reaches the ring's gate; its first puzzle is then free, and solving it
// discovers the family for good. Nothing here can be bought: no entitlement, currency or
// calendar is an input.
//
// Extending: a new family gets a new `Destination` at the end of the list, led to by families
// already in the graph. Never move, re-ring or remove one (a player's charted destinations must
// stay charted), and never derive a gate from how many families the catalogue holds. See
// docs/ODYSSEY.md.

public enum OdysseyDiscovery {
    /// Discovered from the start: number, picture, path, placement and move-planning puzzles,
    /// each with a Lunar band.
    public static let starters: [PuzzleKind] = [.sudoku, .latinSquare, .nonogram, .maze, .queens, .towerOfHanoi]

    // MARK: The frontier

    public enum Ring: Int, CaseIterable, Sendable, Identifiable, Comparable {
        case nearOrbit, homeSystem, neighbouringStars, galaxy, deepField

        public var id: Int { rawValue }
        public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

        public var name: String {
            switch self {
            case .nearOrbit: "Near orbit"
            case .homeSystem: "Home system"
            case .neighbouringStars: "Neighbouring stars"
            case .galaxy: "Across the galaxy"
            case .deepField: "Deep field"
            }
        }

        /// Mastery marks needed: one mark for every difficulty cleared in a discovered family.
        public var requiredMarks: Int {
            switch self {
            case .nearOrbit: 3
            case .homeSystem: 9
            case .neighbouringStars: 18
            case .galaxy: 28
            case .deepField: 40
            }
        }

        /// Discovered families that must also have been cleared at a harder level.
        public var requiredDepth: (difficulty: Difficulty, families: Int)? {
            switch self {
            case .nearOrbit, .homeSystem: nil
            case .neighbouringStars: (.medium, 2)
            case .galaxy: (.hard, 1)
            case .deepField: (.hard, 2)
            }
        }
    }

    public struct Destination: Sendable, Hashable, Identifiable {
        public let kind: PuzzleKind
        public let ring: Ring
        /// Families that lead here. Discovering any one of them opens the route.
        public let routes: [PuzzleKind]
        public var id: PuzzleKind { kind }

        public init(kind: PuzzleKind, ring: Ring, routes: [PuzzleKind]) {
            self.kind = kind
            self.ring = ring
            self.routes = routes
        }
    }

    public static let destinations: [Destination] = [
        .init(kind: .takuzu, ring: .nearOrbit, routes: [.sudoku, .nonogram]),
        .init(kind: .futoshiki, ring: .nearOrbit, routes: [.latinSquare, .sudoku]),
        .init(kind: .pegSolitaire, ring: .nearOrbit, routes: [.towerOfHanoi, .queens]),
        .init(kind: .mapColouring, ring: .nearOrbit, routes: [.queens, .maze]),

        .init(kind: .magicSquare, ring: .homeSystem, routes: [.futoshiki, .latinSquare]),
        .init(kind: .lightUp, ring: .homeSystem, routes: [.takuzu, .mapColouring]),
        .init(kind: .knightsTour, ring: .homeSystem, routes: [.mapColouring, .pegSolitaire]),
        .init(kind: .sowing, ring: .homeSystem, routes: [.pegSolitaire]),
        .init(kind: .waterJugs, ring: .homeSystem, routes: [.towerOfHanoi, .futoshiki]),

        .init(kind: .jigsawSudoku, ring: .neighbouringStars, routes: [.magicSquare, .lightUp]),
        .init(kind: .sumCages, ring: .neighbouringStars, routes: [.magicSquare]),
        .init(kind: .shapeFit, ring: .neighbouringStars, routes: [.knightsTour]),
        .init(kind: .storehouseSowing, ring: .neighbouringStars, routes: [.sowing]),

        .init(kind: .skyscrapers, ring: .galaxy, routes: [.jigsawSudoku, .sumCages]),
        .init(kind: .loneNumbers, ring: .galaxy, routes: [.shapeFit, .jigsawSudoku]),
        .init(kind: .kropki, ring: .galaxy, routes: [.sumCages]),

        .init(kind: .cageMath, ring: .deepField, routes: [.kropki, .skyscrapers]),
    ]

    public static func destination(for kind: PuzzleKind) -> Destination? {
        destinations.first { $0.kind == kind }
    }

    /// Families that take part in discovery. Internal experiments stay outside it.
    public static func isCatalogued(_ kind: PuzzleKind) -> Bool {
        starters.contains(kind) || destination(for: kind) != nil
    }

    public static var catalogue: [PuzzleKind] { starters + destinations.map(\.kind) }

    public static func discovered(recorded: Set<PuzzleKind>) -> Set<PuzzleKind> {
        recorded.union(starters)
    }

    // MARK: Mastery and gates

    /// One mark per difficulty the calibrated catalogue offers and the player has cleared, in
    /// discovered families only: a Daily trial or a league result earns nothing until then.
    public static func marks(discovered: Set<PuzzleKind>, cleared: [PuzzleKind: Set<Difficulty>]) -> Int {
        discovered.filter(isCatalogued).reduce(0) { total, kind in
            total + (cleared[kind] ?? []).intersection(CalibratedPuzzleGenerator.availableDifficulties(for: kind)).count
        }
    }

    /// Discovered families with a clear at `difficulty` or harder.
    public static func families(clearedAtLeast difficulty: Difficulty, discovered: Set<PuzzleKind>,
                                cleared: [PuzzleKind: Set<Difficulty>]) -> Int {
        discovered.filter { kind in
            isCatalogued(kind) && (cleared[kind] ?? []).contains { $0 >= difficulty }
        }.count
    }

    public enum State: Sendable, Equatable {
        case discovered
        /// The free puzzle is open.
        case charted
        /// A route leads here, but the ring's gate isn't met yet.
        case locked
        /// No route leads here yet.
        case hidden
    }

    public static func state(of destination: Destination, discovered: Set<PuzzleKind>,
                             cleared: [PuzzleKind: Set<Difficulty>]) -> State {
        if discovered.contains(destination.kind) { return .discovered }
        guard destination.routes.contains(where: discovered.contains) else { return .hidden }
        let ring = destination.ring
        guard marks(discovered: discovered, cleared: cleared) >= ring.requiredMarks else { return .locked }
        if let depth = ring.requiredDepth,
           families(clearedAtLeast: depth.difficulty, discovered: discovered, cleared: cleared) < depth.families {
            return .locked
        }
        return .charted
    }

    // MARK: The free discovery puzzle

    /// Never change it: it is in save data.
    public static let packPrefix = Expedition.packPrefix + "discovery."

    /// The family's easiest qualified band. Some start at Solar; none is given an invented Lunar.
    public static func difficulty(for kind: PuzzleKind) -> Difficulty {
        CalibratedPuzzleGenerator.availableDifficulties(for: kind).first ?? .easy
    }

    public static func packID(for kind: PuzzleKind, calibrated: Bool) -> String {
        packPrefix + (calibrated ? "c1." : "v1.") + kind.rawValue
    }

    public static func parse(packID: String) -> (kind: PuzzleKind, calibrated: Bool)? {
        guard packID.hasPrefix(packPrefix) else { return nil }
        let parts = packID.dropFirst(packPrefix.count).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0] == "c1" || parts[0] == "v1",
              let kind = PuzzleKind(rawValue: String(parts[1])), destination(for: kind) != nil else { return nil }
        return (kind, parts[0] == "c1")
    }

    public static func pack(id: String) -> PuzzlePack? {
        guard let parsed = parse(packID: id) else { return nil }
        let kind = parsed.kind
        let tier = difficulty(for: kind)
        let level = PackLevel(ref: PackLevelRef(packID: id, index: 0), kind: kind, difficulty: tier,
                              seed: Seeds.combine(0x4449_5343_4F56_0001, Seeds.code(for: id)), size: nil)
        return PuzzlePack(id: id, name: kind.displayName, regionID: "expedition-discovery", origin: "Discovery",
                          blurb: kind.tagline, stages: [.init(kind: kind, difficulty: tier, count: 1, size: nil)],
                          levels: [level])
    }

    public static func ref(for kind: PuzzleKind, calibrated: Bool) -> PackLevelRef {
        PackLevelRef(packID: packID(for: kind, calibrated: calibrated), index: 0)
    }

    // MARK: Chart layout

    /// A point on the frontier chart, with the home worlds at the centre and x, y in -1...1.
    /// Platform-neutral, like the Expedition map.
    public static func chartPosition(of kind: PuzzleKind) -> Expedition.MapPoint {
        let radius: Double
        let peers: [PuzzleKind]
        let turn: Double
        if starters.contains(kind) {
            radius = 0.17
            peers = starters
            turn = 0
        } else if let ring = destination(for: kind)?.ring {
            radius = 0.36 + 0.16 * Double(ring.rawValue)
            peers = destinations.filter { $0.ring == ring }.map(\.kind)
            turn = 37 * Double(ring.rawValue + 1)
        } else {
            return Expedition.MapPoint(x: 0, y: 0)
        }
        let slot = peers.firstIndex(of: kind) ?? 0
        let angle = (turn - 90 + 360 * Double(slot) / Double(max(peers.count, 1))) * .pi / 180
        return Expedition.MapPoint(x: radius * cos(angle), y: radius * sin(angle))
    }
}
