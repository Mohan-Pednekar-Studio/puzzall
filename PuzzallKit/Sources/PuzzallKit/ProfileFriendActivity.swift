/// Presentation-only summary of actually loaded, actionable friend turns.
public enum ProfileFriendActivity {
    public struct Turn: Sendable {
        public let scope: SocialAccountScope
        public let requiresPlayer: Bool
        public let sentByPlayer: Bool
        public let finished: Bool

        public init(scope: SocialAccountScope, requiresPlayer: Bool, sentByPlayer: Bool, finished: Bool) {
            self.scope = scope
            self.requiresPlayer = requiresPlayer
            self.sentByPlayer = sentByPlayer
            self.finished = finished
        }
    }

    /// Nil means unavailable, unconfirmed, or a different account/revision. A confirmed
    /// zero is deliberately not advertised in the compact Profile tile.
    public static func count(current: SocialAccountScope?, confirmed: SocialAccountScope?,
                             turns: [Turn]) -> Int? {
        guard let current, confirmed == current else { return nil }
        return turns.filter {
            $0.scope == current && $0.requiresPlayer && !$0.sentByPlayer && !$0.finished
        }.count
    }
}
