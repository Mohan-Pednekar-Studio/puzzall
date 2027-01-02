import Foundation

/// Neutral, free local solo session state shared by public browser/native hosts.
/// No I/O, provider, timer, wallet or remote authority. Callers own the distinct
/// namespace and atomic storage; never import an unrelated profile.
public struct LocalSoloProgress: Sendable {
    public enum Failure: Error, Equatable, Sendable {
        case invalidNamespace, invalidSave, unavailablePuzzle, unavailableMove, limitReached
    }
    /// Profiles are supplied by the host, not by saved bytes. Public solo
    /// defaults to released; internal practice uses a separate namespace.
    public enum CatalogueProfile: Sendable {
        case released, internalPractice
        public var kinds:[PuzzleKind] {
            switch self {case .released: PuzzleKind.releasedKindsV1;case .internalPractice: PuzzleKind.internalSoloKindsV1}
        }
        fileprivate func accepts(namespace:String)->Bool {
            switch self {
            case .released:return !namespace.contains(".internal-practice.")
            case .internalPractice:return namespace.contains(".internal-practice.")
            }
        }
    }
    private struct Recipe: Codable, Sendable {
        let kind: PuzzleKind
        let difficulty: Difficulty
        let seed: String
    }
    private struct Save: Codable, Sendable {
        let format: String
        var solved: Int
        var recipe: Recipe?
        var actions: [CanonicalBoardAction]
    }
    public static let actionLimit = 10_000
    public static let byteLimit = 2_000_000
    private var state: Save
    public let profile: CatalogueProfile
    public private(set) var session: GameSession?
    public var solved: Int { state.solved }
    public var namespace: String { state.format }

    public init(namespace: String,profile:CatalogueProfile = .released) throws {
        guard Self.validNamespace(namespace),profile.accepts(namespace:namespace) else { throw Failure.invalidNamespace }
        self.profile=profile
        state = Save(format: namespace, solved: 0, recipe: nil, actions: [])
        session = nil
    }
    private static func validNamespace(_ name: String) -> Bool {
        !name.isEmpty && name.utf8.count <= 100 && name.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 46 }
    }
    private static func allowed(_ action: CanonicalBoardAction, for kind: PuzzleKind) -> Bool {
        switch action {
        case .set: return kind != .maze && !kind.isMoveBased
        case .paint: return [.nonogram, .shapeFit].contains(kind)
        case .mazeDraw, .mazeRemove: return kind == .maze
        case .note: return kind.usesNumberPad
        case .move: return kind.isMoveBased
        case .undo: return true
        default: return false // Paid/help/competitive actions have no public local-solo route.
        }
    }
    private static func reproduce(_ recipe: Recipe,profile:CatalogueProfile) -> Puzzle? {
        guard profile.kinds.contains(recipe.kind), let seed = UInt64(recipe.seed),
              CalibratedPuzzleGenerator.supports(recipe.difficulty, for: recipe.kind),
              let puzzle = CalibratedPuzzleGenerator.replay(kind: recipe.kind, difficulty: recipe.difficulty, seed: seed),
              puzzle.seed == seed, PuzzleValidator.validate(puzzle).isValid else { return nil }
        return puzzle
    }
    public static func restore(_ data: Data, namespace: String,profile:CatalogueProfile = .released) throws -> Self {
        guard validNamespace(namespace),profile.accepts(namespace:namespace) else { throw Failure.invalidNamespace }
        guard !data.isEmpty, data.count <= byteLimit,
              let decoded = try? JSONDecoder().decode(Save.self, from: data), decoded.format == namespace,
              (0...1_000_000).contains(decoded.solved), decoded.actions.count <= actionLimit else { throw Failure.invalidSave }
        var result = try Self(namespace: namespace,profile:profile)
        if let recipe = decoded.recipe {
            guard let puzzle = reproduce(recipe,profile:profile) else { throw Failure.invalidSave }
            var game = GameSession(puzzle: puzzle)
            for action in decoded.actions {
                guard allowed(action, for: puzzle.kind), let next = try? action.replay(on: game) else { throw Failure.invalidSave }
                game = next
            }
            result.session = game
        } else if !decoded.actions.isEmpty { throw Failure.invalidSave }
        result.state = decoded
        return result
    }
    public func encoded() throws -> Data {
        let data = try JSONEncoder().encode(state)
        guard data.count <= Self.byteLimit else { throw Failure.limitReached }
        return data
    }
    /// Generate from the actual supported band; no fallback relabels a board.
    /// The caller may run this value-type operation off the UI actor and must
    /// explicitly confirm replacement of an unfinished local board.
    public mutating func start(kind: PuzzleKind, difficulty: Difficulty, seed: UInt64) throws {
        guard profile.kinds.contains(kind), CalibratedPuzzleGenerator.supports(difficulty, for: kind),
              let puzzle = CalibratedPuzzleGenerator.generate(kind: kind, difficulty: difficulty, seed: seed),
              PuzzleValidator.validate(puzzle).isValid else { throw Failure.unavailablePuzzle }
        state.recipe = Recipe(kind: kind, difficulty: difficulty, seed: String(puzzle.seed))
        state.actions = []
        session = GameSession(puzzle: puzzle)
    }
    public mutating func restart() throws {
        guard let original = session, !original.completed else { throw Failure.unavailableMove }
        state.actions = []
        session = GameSession(puzzle: original.puzzle)
    }
    public mutating func apply(_ action: CanonicalBoardAction) throws {
        guard let original = session, !original.completed,
              Self.allowed(action, for: original.puzzle.kind), let updated = try? action.replay(on: original) else { throw Failure.unavailableMove }
        guard state.actions.count < Self.actionLimit else { throw Failure.limitReached }
        // Commit only after both state limits pass; caller can then commit storage atomically.
        var next = self
        next.state.actions.append(action)
        if updated.completed { next.state.solved = min(1_000_000, next.state.solved + 1) }
        next.session = updated
        _ = try next.encoded()
        self = next
    }
}
