import Foundation
import PuzzleCore

/// Read-only availability. The same admission gate owns real puzzle access;
/// a reminder can never spend a Photon, start a board or change rank.
@MainActor
enum ReminderAvailability {
    static func dailyKinds(day: DayKey, store: ProgressStore, purchases: Purchases) -> [Difficulty: Set<PuzzleKind>] {
        guard day == store.currentGameDay, purchases.hasLoaded, store.walletReady else { return [:] }
        let policy = purchases.policy(for: store)
        let precleared = store.dailyPreclearedTiers(day).union(policy.dailyPreclearedTiers)
        let bank = store.tokensNow
        var result: [Difficulty: Set<PuzzleKind>] = [:]
        for tier in store.openDailyTiers(day) where !precleared.contains(tier) {
            let solved = store.dailyCompleted(day, tier: tier)
            for kind in store.dailyKinds(day, tier: tier) where !solved.contains(kind) {
                let route = GameRoute.daily(kind, day, tier: tier)
                guard GameAdmission.access(route, store: store, policy: policy).isPlayable else { continue }
                if let attempt = GameAdmission.attempt(route, store: store) {
                    let cost = policy.attemptCost(attempt.difficulty, retry: attempt.retry)
                    let voucher = (tier == .hard || tier == .expert) && store.freeAttemptsLeft(today: day) > 0
                    guard bank.stored >= cost || voucher else { continue }
                }
                result[tier, default: []].insert(kind)
            }
        }
        return result
    }

    /// Never confuse a local simulated season or Dev preview with a real
    /// joined ranked occurrence. An open real attempt is resumable, not new.
    static func rankedSlots(store: ProgressStore, authority: CanonicalSoloAuthority?) -> Set<Int> {
        guard let authority, authority.weeklyLeagueConfigured, authority.mayMutate,
              store.saveKey == ProgressStore.playerSaveKey, store.league.hasJoined,
              !store.leagueRankPending, let ledger = store.league.weeklyLedger,
              ledger.isRanked, ledger.isValid, let entry = store.league.weeklyEntry,
              ledger.week.contains(store.currentLeagueDay) else { return [] }
        let seconds = store.now().timeIntervalSince1970
        return Set(ledger.announced.compactMap { slot in
            guard ledger.best[slot.number] == nil else { return nil }
            return ledger.openAttempt?.slot == slot || ledger.available(slot, at: seconds, entry: entry) ? slot.number : nil
        })
    }
}
