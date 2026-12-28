import Foundation

/// A short, replayable lesson using the actual puzzle engine. There is no player save, clock,
/// leaderboard, entitlement or real Photon wallet in this value. Each lesson gets its own help.
public struct TutorialPractice: Sendable {
    public private(set) var session: GameSession
    public private(set) var usedHint = false
    public private(set) var usedCheck = false
    public private(set) var madeMove = false
    public private(set) var hint: Hint?
    public private(set) var hintDepth: HintDepth = .look

    public init(puzzle: Puzzle) {
        session = GameSession(puzzle: puzzle)
    }

    /// Exactly one sample Hint and Check are included; deepening the existing Hint is free.
    public var freePhotons: Int { 2 - (usedHint ? 1 : 0) - (usedCheck ? 1 : 0) }
    public var isComplete: Bool { session.completed || (usedHint && usedCheck && madeMove) }
    public var hintCells: Set<Int> { Set(hint?.cells(at: hintDepth) ?? []) }

    /// A lesson uses the same validated board command reducer as real play. Only the practice
    /// copy changes; there is no route into payment, score, statistics or the player's save.
    @discardableResult
    public mutating func apply(_ action: CanonicalBoardAction) -> Bool {
        guard !isComplete else { return false }
        switch action {
        case .hint:
            guard !usedHint, let next = session.nextHint,
                  let updated = try? action.replay(on: session) else { return false }
            session = updated
            usedHint = true
            hint = next
            hintDepth = .look
            return true
        case .deepenHint:
            guard let hint, hintDepth == .look, session.nextHint == hint,
                  let updated = try? action.replay(on: session) else { return false }
            session = updated
            hintDepth = .rule
            return true
        case .check:
            guard !usedCheck, let updated = try? action.replay(on: session) else { return false }
            session = updated
            usedCheck = true
            return true
        default:
            guard let updated = try? action.replay(on: session) else { return false }
            switch action {
            case .set(_, let value), .paint(_, let value):
                if value != nil { madeMove = true }
            case .mazeDraw, .move: madeMove = true
            default: break
            }
            session = updated
            hint = nil
            hintDepth = .look
            return true
        }
    }
}

public extension TokenBank {
    /// The initial tutorial fills only the Core. A larger retained balance is never reduced,
    /// neither Vault is changed, and this helper does not create or consume a reward receipt.
    func refilledForInitialTutorial(at date: Date) -> TokenBank {
        let bank = settled(at: date)
        return TokenBank(stored: max(bank.stored, bank.capacity), since: max(bank.since, date),
                         plan: bank.plan, purchased: bank.purchased, earned: bank.earned,
                         leagueBonus: bank.leagueBonus)
    }
}
