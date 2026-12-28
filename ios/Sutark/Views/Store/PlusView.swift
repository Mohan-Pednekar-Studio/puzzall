import PuzzleCore
import SwiftUI

/// Links shown beside anything the player can buy.
enum LegalLinks {
    /// Apple's standard licence agreement, which covers Sutark until it has its own terms.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// Sutark's privacy policy. Not published yet; the link appears once this is set.
    static let privacyPolicy: URL? = nil
}

private let plusTint = Color(red: 1.0, green: 0.80, blue: 0.36)

/// Both entry points lead to the same comparison; the reason is contextual, not a different offer.
struct PlusView: View {
    var reason: String?
    var body: some View { MembershipComparisonView(reason: reason, entry: .infinity) }
}

struct MembershipComparisonView: View {
    var reason: String?
    var entry: MembershipTier
    @Environment(Purchases.self) private var purchases
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var busy = false
    @State private var message: String?

    private var tiers: [MembershipTier] { MembershipTier.allCases }
    private func tint(_ tier: MembershipTier) -> Color {
        switch tier {
        case .free: .mint
        case .eternity: odysseyTint
        case .infinity: plusTint
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Choose your universe")
                    .font(.system(.title2, design: .rounded, weight: .heavy))
                    .accessibilityAddTraits(.isHeader)
                    .padding(.trailing, 36)
                if let reason {
                    Text(reason).font(.footnote).foregroundStyle(.white.opacity(0.75))
                }
                Label("League play is free and unaided for everyone.", systemImage: "scalemass.fill")
                    .font(.footnote).foregroundStyle(.white.opacity(0.85))

                tierHeaders
                offers
                if purchases.isTestStore {
                    Label(purchases.testStoreDescription, systemImage: "testtube.2")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("test-store-note")
                }
                if let message {
                    Text(message).font(.footnote)
                        .accessibilityIdentifier(entry == .eternity ? "odyssey-message" : "store-message")
                }
                Button("Restore purchases") { restore() }
                    .font(.subheadline.weight(.semibold))
                    .disabled(busy)
                    .accessibilityIdentifier(entry == .eternity ? "odyssey-restore" : "restore-purchases")
                if purchases.canRefundCanonicalAnnual {
                    Button("Refund mock annual") {
                        busy = true
                        Task {
                            message = await purchases.refundCanonicalAnnual() ? "Mock annual refunded." : "Could not confirm mock refund."
                            busy = false
                        }
                    }
                    .disabled(busy || !purchases.mockActionsAvailable)
                    .accessibilityIdentifier("canonical-mock-refund-annual")
                }
                if !purchases.isCanonicalMock { FinePrint() }
                comparison
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .overlay(alignment: .topTrailing) { SheetCloseButton() }
        .task { await purchases.loadItems() }
        .accessibilityIdentifier("membership-comparison")
    }

    private var tierHeaders: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            ForEach(tiers) { tier in
                VStack(spacing: 4) {
                    Image(systemName: tier == .free ? "star" : tier == .eternity ? "infinity" : "sparkles")
                        .font(.headline).foregroundStyle(tint(tier))
                    Text(tier.name).font(.subheadline.weight(.heavy))
                    if let name = tier.purchaseName, let native = tier.nativePurchaseName {
                        Text(name).font(.caption.weight(.semibold))
                        Text(native).font(.caption)
                    } else {
                        Text("Always free").font(.caption)
                    }
                    Text(tier == .free ? "No purchase" : tier == .eternity ? "Buy once" : "Subscription")
                        .font(.caption2).foregroundStyle(.white.opacity(0.72))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .cosmicCard(tint(tier), radius: 14)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("membership-tier-\(tier.rawValue)")
            }
        }
    }

    @ViewBuilder private var offers: some View {
        if purchases.ownsOdyssey {
            status("Eternity · Owned", tier: .eternity, id: "odyssey-active")
        } else {
            if purchases.hasPlus {
                status("Eternity · Included while Infinity is active", tier: .eternity, id: "odyssey-active")
            }
            if let item = purchases.odyssey {
                offer(item, title: "Go Eternal · Nirantar", detail: purchases.hasPlus ? "Keep Eternity after subscription" : "One-time purchase",
                      period: "", tier: .eternity, id: "odyssey-buy")
            } else {
                availability("Eternity")
            }
        }
        if purchases.hasPlus {
            status("Infinity · Active", tier: .infinity, id: "plus-active")
        } else {
            if let item = purchases.plusYearly {
                offer(item, title: "Go Infinite · Anant", detail: purchases.ownsOdyssey ? "Yearly · Eternity already owned" : "Yearly · Eternity to keep",
                      period: "/ year", tier: .infinity, id: "plus-yearly")
            }
            if let item = purchases.plusMonthly {
                offer(item, title: "Go Infinite · Anant", detail: "Monthly · Eternity while active",
                      period: "/ month", tier: .infinity, id: "plus-monthly")
            }
            if purchases.plusYearly == nil && purchases.plusMonthly == nil { availability("Infinity") }
        }
    }

    private func availability(_ name: String) -> some View {
        Text(purchases.hasLoadedItems ? "\(name) is not available to buy right now." : "Loading \(name) price…")
            .font(.footnote).foregroundStyle(.white.opacity(0.72))
    }

    private func status(_ title: String, tier: MembershipTier, id: String) -> some View {
        Label(title, systemImage: "checkmark.seal.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint(tier))
            .accessibilityIdentifier(id)
    }

    private func offer(_ item: StoreItem, title: String, detail: String, period: String, tier: MembershipTier, id: String) -> some View {
        Button { buy(item) } label: {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.subheadline.weight(.heavy)).foregroundStyle(tint(tier))
                    Text(detail).font(.caption).foregroundStyle(.white.opacity(0.8))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(period.isEmpty ? item.displayPrice : "\(item.displayPrice) \(period)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
            }
            .padding(12)
            .cosmicCard(tint(tier), radius: 14)
        }
        .buttonStyle(PressableStyle())
        .disabled(busy || !purchases.mockActionsAvailable)
        .accessibilityIdentifier(id)
    }

    private var comparison: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Compare benefits").font(.headline).accessibilityAddTraits(.isHeader)
            comparisonRow("Daily archive") { tier in
                tier.entitlements.ownsAllContent ? "All days" : "Last \(purchases.rules.freeArchiveDays) days"
            }
            comparisonRow("Extra daily puzzles") { tier in
                tier.policy(rules: purchases.rules).access(to: .dailyExtras).isPlayable ? "Included" : "—"
            }
            comparisonRow("Solo daily head start") { tier in
                let count = tier.policy(rules: purchases.rules).dailyPreclearedTiers.count
                return count == 0 ? "None" : "\(count) pre-cleared"
            }
            comparisonRow("Odyssey systems") { tier in
                tier.entitlements.ownsAllContent ? "All systems" : "Opening systems"
            }
            comparisonRow("Photon Core · base capacity") { tier in
                String(tier.entitlements.tokenPlan.capacity)
            }
            comparisonRow("Photon refill · one per") { tier in
                "\(Int(tier.entitlements.tokenPlan.refill / 60)) min"
            }
            comparisonRow("Optional rewarded ads") { tier in
                tier.policy(rules: purchases.rules).hintNeedsAd ? "If offered" : "No ads"
            }
            ForEach(Difficulty.allCases) { difficulty in
                comparisonRow("\(difficulty.displayName) · first attempt") { tier in
                    let cost = tier.policy(rules: purchases.rules).attemptCost(difficulty)
                    return cost == 0 ? "Free" : "\(cost) Photon\(cost == 1 ? "" : "s")"
                }
            }
            comparisonRow("Deeper stats") { tier in
                tier.policy(rules: purchases.rules).access(to: .deepStats).isPlayable ? "Included" : "—"
            }
            comparisonRow("Premium skies") { tier in
                let paidSkies = purchases.rules.plusSkies ?? StoreRules.standardPlusSkies
                return String(paidSkies.filter { tier.policy(rules: purchases.rules).access(to: .sky($0)).isPlayable }.count)
            }
            comparisonRow("Competitive access") { _ in "Equal" }
            Text("Solo Hint and Check cost \(TokenBank.perHint) and \(TokenBank.perCheck) Photon respectively. A daily head start is not a timed solve. League conditions and rewards are identical. Streak skies remain free to earn. Odyssey still requires exploration; purchases never skip its route.")
                .font(.footnote).foregroundStyle(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .cosmicCard(.white, radius: 16)
    }

    private func comparisonRow(_ title: String, value: @escaping (MembershipTier) -> String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 6))
            layout {
                ForEach(tiers) { tier in
                    VStack(spacing: 2) {
                        Text(tier.name).font(.caption2).foregroundStyle(tint(tier))
                        Text(value(tier)).font(.caption.weight(.medium))
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            Divider().overlay(Theme.panelStroke)
        }
    }

    private func buy(_ item: StoreItem) {
        busy = true
        Task {
            let outcome = await purchases.buy(item)
            busy = false
            switch outcome {
            case .purchased, .cancelled: message = nil
            case .pending: message = purchases.isCanonicalMock ? "Mock purchase awaiting online confirmation. Reconnect to recover." : "Your purchase is waiting for approval."
            case .failed(let text): message = text
            }
        }
    }

    private func restore() {
        busy = true
        Task {
            message = await purchases.restoreAndDescribe()
            busy = false
        }
    }
}

/// The subscription terms Apple requires beside a purchase button.
struct FinePrint: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Anant (SuTark Infinity) renews automatically at the price shown until you cancel. Payment is charged to your Apple Account. Cancel at least 24 hours before the end of a period in your Apple Account's subscription settings. Nirantar (SuTark Eternity) is a one-time purchase and stays yours.")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                Link("Terms of Use", destination: LegalLinks.terms)
                if let privacy = LegalLinks.privacyPolicy {
                    Link("Privacy Policy", destination: privacy)
                }
            }
            .font(.caption.weight(.semibold))
        }
    }
}
