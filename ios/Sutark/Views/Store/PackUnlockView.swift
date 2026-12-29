import PuzzleCore
import SwiftUI

/// What a locked game route needs, shown instead of the game.
struct UnlockSheet: View {
    let lock: Lock
    /// Plays the locked Galactic or Cosmic attempt once an ad has unlocked it. Nil where an ad
    /// can't unlock the route.
    var adUnlock: (() -> Void)? = nil
    /// The level of the locked attempt, which sets its price in streak tokens.
    var attemptDifficulty: Difficulty = .hard
    @Environment(ProgressStore.self) private var store

    var body: some View {
        switch lock {
        case .pack:
            Text("World collections are now free to explore.").padding(40)
                .overlay(alignment: .topTrailing) { SheetCloseButton() }
        case .archive:
            OdysseyView(reason: "Daily challenges older than a week come with Eternity or Infinity. The last 7 days are free.")
        case .difficulty:
            Text("This attempt needs photons.").padding(40)
        case .prerequisite(let previous):
            Text("Clear \(previous.displayName) for this puzzle first.")
                .padding(40)
                .overlay(alignment: .topTrailing) { SheetCloseButton() }
        case .feature(.dailyExtras):
            OdysseyView(reason: "Unlock every extra daily puzzle with Eternity or Infinity.")
        case .feature:
            PlusView(reason: "SuTark Infinity adds skies, deeper stats and extra daily challenges for fun. Competitive play is equal for everyone.")
        case .odyssey:
            OdysseyView(reason: "This star system is in SuTark Eternity. Your route and everything you've explored are kept.")
        case .undiscovered(let kind):
            UndiscoveredNotice(kind: kind)
        case .unavailable:
            Text("There's no puzzle for that day.")
                .padding(40)
                .overlay(alignment: .topTrailing) { SheetCloseButton() }
        case .ladder(let previous):
            Text("Solve all \(DailyChallenge.setSize) \(previous.displayName) puzzles of that day to open the next level.")
                .padding(40)
                .overlay(alignment: .topTrailing) { SheetCloseButton() }
        }
    }
}

/// A family the player hasn't discovered. Opening the frontier is navigation: no haptic.
private struct UndiscoveredNotice: View {
    let kind: PuzzleKind
    @Environment(ProgressStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Text("Discover \(kind.displayName) in Odyssey first.")
                .multilineTextAlignment(.center)
            Button("Show the frontier") {
                dismiss()
                store.frontierRequest += 1
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("undiscovered-open-frontier")
        }
        .padding(40)
        .overlay(alignment: .topTrailing) { SheetCloseButton() }
    }
}

/// A Galactic or Cosmic attempt for a free player. In order: a streak attempt if they have one
/// today, then tokens from the hourly bank (two for Galactic, three for Cosmic). When too few
/// are left, an ad brings five more and pays from them.
/// Plus players never see this.
enum AttemptPayment { case tokens, streakAttempt, streakKey }

struct AdUnlockView: View {
    @Environment(CanonicalSoloAuthority.self) private var authority: CanonicalSoloAuthority?
    let evidence: GameAdmissionEvidence
    let isCurrent: () -> Bool
    let onUnlock: (AttemptPayment, GameAdmissionEvidence) -> Bool
    @Environment(ProgressStore.self) private var store
    @Environment(Purchases.self) private var purchases
    @Environment(\.dismiss) private var dismiss
    @State private var adPresentation: AdmissionAdFlight?
    @State private var adGate = GameDialogFlightGate()
    @State private var pending = false
    @State private var failed = false

    private struct AdmissionAdFlight: Identifiable {
        let id = UUID()
        let evidence: GameAdmissionEvidence
        let canonical: Bool
    }
    private var difficulty: Difficulty { evidence.difficulty }
    private var tokenCost: Int { evidence.tokenCost }
    private var allowVoucher: Bool { evidence.allowVoucher }
    private var allowKey: Bool { evidence.allowKey }
    private var ready: Bool { purchases.hasLoaded && store.walletReady }
    private var offerCurrent: Bool { isCurrent() && evidence.generation == store.saveGeneration && ready }
    private var mayAct: Bool { offerCurrent && !pending && !adGate.busy && (authority?.mayMutate ?? true) }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { _ in
            let bank = store.tokensNow
            let refill = min(bank.reserve, max(0, bank.capacity - bank.stored))
            GameDialogPanel(title: "Start \(difficulty.displayName)", symbol: "sun.max.fill", tint: .yellow,
                            identifier: "attempt-photon-dialog", pending: pending || adGate.busy, close: { dismiss() }) {
                PhotonBalanceCards(bank: bank, now: store.now(), ready: ready,
                                   coreID: "ad-unlock-charges", nextID: "ad-unlock-next")
                if allowVoucher {
                    GameDialogAction(title: "Use a streak attempt", tint: .orange, enabled: mayAct, identifier: "ad-unlock-free") { unlock(.streakAttempt) }
                }
                if allowKey {
                    GameDialogAction(title: "Use a streak key", tint: .orange, enabled: mayAct, identifier: "ad-unlock-key") { unlock(.streakKey) }
                }
                if ready && bank.stored >= tokenCost {
                    GameDialogAction(title: "Play for \(tokenCost) photon\(tokenCost == 1 ? "" : "s")", symbol: "play.fill",
                                     enabled: mayAct, identifier: "ad-unlock-tokens") { unlock(.tokens) }
                } else {
                    Text(ready ? "Need \(tokenCost) photon\(tokenCost == 1 ? "" : "s")" : "Photon balance unavailable.")
                        .font(.subheadline)
                }
                if ready && refill > 0 {
                    GameDialogAction(title: "Refill \(refill) from Vault", symbol: "arrow.down.to.line", tint: .cyan,
                                     enabled: mayAct, identifier: "photon-refill") {
                        guard mayAct else { return }
                        pending = true; failed = false
                        Task {
                            let confirmed: Bool
                            if let authority { confirmed = await authority.perform(.refillVault, in: store) }
                            else { confirmed = store.refillFromReserve() }
                            pending = false
                            guard offerCurrent else { return }
                            if confirmed { Haptics.shared.play(.confirm) } else { failed = true }
                        }
                    }
                }
                if ready && !purchases.hasPlus && (authority == nil || authority?.mayMockCommerce == true)
                    && bank.canOfferAd(for: tokenCost, at: store.now()) {
                    GameDialogAction(title: "Watch ad · +\(TokenBank.perAd) Photons and play", symbol: "play.rectangle.fill",
                                     enabled: mayAct, identifier: "ad-unlock-watch") { startAd() }
                }
                if failed { Text("Action not confirmed. Try again when available.").font(.caption) }
                GameDialogAction(title: "Back", primary: false, enabled: !pending && !adGate.busy) { dismiss() }
            }
        }
        .fullScreenCover(item: $adPresentation) { flight in
            HintAdView(message: "\(TokenBank.perAd) Photons if the ad completes.", waiting: "Play in", reward: "Play now") { earned in
                finishAd(flight, earned: earned)
            }
        }
    }

    private func unlock(_ payment: AttemptPayment) {
        guard mayAct, evidence.allows(payment) else { return }
        pending = true
        failed = !onUnlock(payment, evidence)
        pending = false
    }

    private func validFlight(_ flight: AdmissionAdFlight) -> Bool {
        adGate.owns(flight.id) && flight.evidence == evidence && offerCurrent &&
            flight.canonical == (authority != nil) && !purchases.hasPlus
    }

    private func startAd() {
        guard mayAct, !purchases.hasPlus,
              store.tokensNow.canOfferAd(for: tokenCost, at: store.now()) else { return }
        let flight = AdmissionAdFlight(evidence: evidence, canonical: authority != nil)
        guard adGate.begin(flight.id) else { return }
        if let authority {
            Task {
                guard validFlight(flight) else { adGate.end(flight.id); return }
                let accepted = await authority.perform(.mockAdStart(id: flight.id, cost: flight.evidence.tokenCost), in: store)
                guard validFlight(flight), accepted else { adGate.end(flight.id); failed = true; return }
                adPresentation = flight
            }
        } else { adPresentation = flight }
    }

    private func finishAd(_ flight: AdmissionAdFlight, earned: Bool) {
        guard adGate.beginFinish(flight.id) else { return }
        adPresentation = nil
        guard earned, validFlight(flight) else { adGate.end(flight.id); return }
        Task {
            defer { adGate.end(flight.id) }
            guard validFlight(flight) else { return }
            let credited: Bool
            if let authority, flight.canonical {
                credited = await authority.perform(.mockAdFinish(id: flight.id), in: store)
            } else if !flight.canonical {
                credited = await store.creditCompletedAd(generation: flight.evidence.generation)
            } else { credited = false }
            guard credited, validFlight(flight) else { failed = true; return }
            let accepted = onUnlock(.tokens, flight.evidence)
            if accepted { Haptics.shared.play(.reward) } else { failed = true }
        }
    }
}


/// The game clock, not the device's relative-date formatter, drives both wallet readouts.
struct PhotonRefillReadout {
    let minutes: Int
    /// Elapsed share of the next refill interval, not the Core balance.
    /// The bank settles at the exact timestamp, so a new interval starts at
    /// zero, and a full/over-cap Core has no countdown.
    let fraction: Double
    init?(bank: TokenBank, now: Date) {
        guard let next = bank.nextRefill(at: now) else { return nil }
        let remaining = next.timeIntervalSince(now)
        minutes = max(1, Int((remaining / 60).rounded(.up)))
        fraction = min(1, max(0, 1 - remaining / bank.plan.refill))
    }
    var compact: String { "+1 in \(minutes)m" }
    var spoken: String { "Next Photon in \(minutes) minute\(minutes == 1 ? "" : "s")" }
}

/// Core is the regenerating balance; Vault is permanent and transfers only on request.
struct PhotonShopView: View {
    @Environment(CanonicalSoloAuthority.self) private var authority: CanonicalSoloAuthority?
    @Environment(ProgressStore.self) private var store
    @Environment(Purchases.self) private var purchases
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var message: String?
    @State private var refilling = false

    private var ready: Bool { purchases.hasLoaded && store.walletReady }
    private var mayRefill: Bool { ready && (authority?.mayMutate ?? true) }
    private var availablePacks: [PhotonPack] {
        PhotonPack.allCases.filter { pack in
            guard let item = purchases.items[pack.productID] else { return false }
            return item.kind == .photons(pack) && !item.displayPrice.isEmpty
        }
    }
    // With no actual offers, a compact wallet has no reason to occupy half the
    // screen. All content remains scrollable and can expand to the large detent.
    private var detents: Set<PresentationDetent> {
        if typeSize.isAccessibilitySize { return [.large] }
        if purchases.sellsPhotons && !availablePacks.isEmpty && purchases.mockActionsAvailable && ready {
            return [.medium, .large]
        }
        return [.height(300), .large]
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { _ in
            let _ = store.clockRevision
            let bank = store.tokensNow
            let now = store.now()
            let refill = min(bank.reserve, max(0, bank.capacity - bank.stored))
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Photons")
                        .font(.system(.title2, design: .rounded, weight: .heavy))
                        .foregroundStyle(Theme.hint)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.trailing, 48)
                    core(bank, now: now)
                    vault(bank, refill: refill)
                    packs
                    if let message {
                        Text(message).font(.footnote)
                            .accessibilityIdentifier("photons-store-message")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .accessibilityIdentifier("photons-scroll")
        }
        .foregroundStyle(.white)
        .overlay(alignment: .topTrailing) { SheetCloseButton() }
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .presentationBackground {
            ZStack {
                LinearGradient(colors: [Theme.spaceTop, Theme.space], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [Theme.difficultyTint.opacity(0.22), .clear], center: .topLeading, startRadius: 0, endRadius: 320)
            }
            .ignoresSafeArea()
        }
        .task { await purchases.loadItems() }
    }

    private func core(_ bank: TokenBank, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Keep the balance and refill as sibling accessibility elements.
            // The larger accessibility sizes stack instead of squeezing them.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    coreBalance(bank)
                    coreStatus(bank, now: now, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 12) {
                    coreBalance(bank)
                    Spacer(minLength: 0)
                    coreStatus(bank, now: now, alignment: .trailing)
                }
            }
            if ready, bank.leagueBonus > 0 {
                Text("+\(bank.leagueBonus) capacity from League")
                    .font(.caption).foregroundStyle(.white.opacity(0.8))
                    .accessibilityIdentifier("league-reserve-cap")
            }
        }
        .padding(14)
        .cosmicCard(Theme.difficultyTint)
    }

    private func coreBalance(_ bank: TokenBank) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().strokeBorder(Theme.hint.opacity(0.17), lineWidth: 4)
                if ready {
                    let fraction = Double(min(max(0, bank.stored), bank.capacity)) / Double(max(1, bank.capacity))
                    Circle().trim(from: 0, to: CGFloat(fraction))
                        .stroke(Theme.hint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(2)
                }
                Image(systemName: "sun.max.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.hint)
            }
            .frame(width: 54, height: 54)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Core").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.hint)
                Text(ready ? "\(bank.stored)/\(bank.capacity)" : "—")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ready ? "Core \(bank.stored)/\(bank.capacity)" : "Core balance loading")
        .accessibilityIdentifier("photons-active")
    }

    @ViewBuilder
    private func coreStatus(_ bank: TokenBank, now: Date, alignment: HorizontalAlignment) -> some View {
        if ready {
            if let next = PhotonRefillReadout(bank: bank, now: now) {
                VStack(alignment: alignment, spacing: 2) {
                    Text("Next +1").font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.75))
                    Text("\(next.minutes)m")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(next.spoken)
                .accessibilityIdentifier("photons-next-refill")
            } else if bank.stored > bank.capacity {
                VStack(alignment: alignment, spacing: 2) {
                    Text("Over cap").font(.subheadline.weight(.semibold))
                    Text("Extra retained").font(.caption).foregroundStyle(.white.opacity(0.75))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Extra Photons retained")
                .accessibilityIdentifier("photons-core-state")
            } else {
                Label("Core full", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.hint)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Core full")
                    .accessibilityIdentifier("photons-core-state")
            }
        } else {
            Text(purchases.hasLoaded ? "Awaiting balance…" : "Loading…")
                .font(.caption).foregroundStyle(.white.opacity(0.8))
                .accessibilityLabel(purchases.hasLoaded ? "Waiting for confirmed balance" : "Loading balance")
                .accessibilityIdentifier("photons-loading")
        }
    }

    private func vault(_ bank: TokenBank, refill: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Label("Vault", systemImage: "lock.shield.fill")
                    .font(.headline).foregroundStyle(.cyan)
                Spacer(minLength: 8)
                Text(ready ? bank.reserve.formatted() : "—")
                    .font(.title2.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(ready ? "Vault \(bank.reserve.formatted()) Photons" : "Vault balance loading")
            .accessibilityIdentifier("photons-reserve")
            if ready {
                if refill > 0 && (mayRefill || refilling) {
                    Button(action: refillVault) {
                        Label(refilling ? "Refilling…" : "Refill \(refill) from Vault", systemImage: "arrow.down.circle")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(.cyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .disabled(refilling || !mayRefill)
                    .accessibilityIdentifier("photons-refill")
                } else {
                    Text(bank.reserve == 0 ? "Vault empty" : bank.stored >= bank.capacity ? "Core full" : "Reconnect to refill")
                        .font(.caption).foregroundStyle(.white.opacity(0.8))
                        .accessibilityIdentifier("photons-vault-state")
                }
            }
            Text("Stored Photons never expire.")
                .font(.caption).foregroundStyle(.white.opacity(0.75))
        }
        .padding(14)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.cyan.opacity(0.25)))
    }

    @ViewBuilder private var packs: some View {
        if purchases.sellsPhotons {
            let available = availablePacks
            if !purchases.hasLoadedItems && available.isEmpty {
                Label("Loading Photon packs…", systemImage: "hourglass")
                    .font(.caption).foregroundStyle(.white.opacity(0.8))
                    .accessibilityIdentifier("photons-store-loading")
            } else if available.isEmpty || !purchases.mockActionsAvailable || !ready {
                Text("Photon packs are unavailable right now.")
                    .font(.caption).foregroundStyle(.white.opacity(0.8))
                    .accessibilityIdentifier("photons-store-unavailable")
            } else {
                SectionTitle(text: "Get Photons")
                ForEach(available, id: \.self) { pack in
                    if let item = purchases.items[pack.productID] {
                        Button { buy(pack) } label: {
                            Group {
                                if typeSize.isAccessibilitySize {
                                    VStack(alignment: .leading, spacing: 8) {
                                        packIdentity(pack)
                                        Text(item.displayPrice).font(.subheadline.bold()).monospacedDigit()
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                } else {
                                    HStack(spacing: 12) {
                                        packIdentity(pack)
                                        Spacer(minLength: 8)
                                        Text(item.displayPrice).font(.subheadline.bold()).monospacedDigit()
                                    }
                                }
                            }
                            .padding(12)
                            .frame(minHeight: 44)
                            .cosmicCard(Theme.difficultyTint)
                        }
                        .buttonStyle(.plain)
                        .disabled(purchases.buyingPhotons || !ready || !purchases.mockActionsAvailable)
                        .accessibilityLabel("\(pack.name), \(pack.amount) Photons, \(item.displayPrice)")
                        .accessibilityIdentifier("photons-buy-\(pack.rawValue)")
                    }
                }
                if purchases.isTestStore {
                    Label(purchases.testStoreDescription, systemImage: "testtube.2")
                        .font(.caption.weight(.semibold)).foregroundStyle(.orange)
                }
            }
        }
    }

    private func packIdentity(_ pack: PhotonPack) -> some View {
        HStack(spacing: 12) {
            Image(systemName: pack.symbol).font(.title2).foregroundStyle(Theme.hint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(pack.name).font(.headline)
                Text("\(pack.amount.formatted()) Photons").font(.caption)
            }
        }
    }

    private func refillVault() {
        let bank = store.tokensNow
        guard !refilling, mayRefill, bank.reserve > 0, bank.stored < bank.capacity else { return }
        if let authority {
            refilling = true
            Task {
                defer { refilling = false }
                if await authority.perform(.refillVault, in: store) { Haptics.shared.play(.confirm) }
                else { message = "Refill not confirmed. Check your connection." }
            }
        } else if store.refillFromReserve() {
            Haptics.shared.play(.confirm)
        }
    }

    private func buy(_ pack: PhotonPack) {
        Task {
            switch await purchases.buyPhotons(pack, store: store) {
            case .purchased: message = "\(pack.amount.formatted()) Photons added to Vault."
            case .pending: message = purchases.isCanonicalMock ? "Mock purchase awaiting confirmation. Reconnect to recover." : "Your purchase is waiting for approval."
            case .cancelled: message = nil
            case .failed(let text): message = text
            }
        }
    }
}
