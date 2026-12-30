import PuzzleCore
import SwiftUI

/// Picks a sky in Settings. Locked skies say how to get them; Plus skies open the Plus page.
struct SkyPicker: View {
    let today: DayKey
    @Environment(ProgressStore.self) private var store
    @Environment(Purchases.self) private var purchases
    @State private var showPlus = false

    var body: some View {
        let reached = store.streak(today: today).milestonesReached
        let policy = purchases.policy(for: store)
        // A chosen Plus sky falls back to Cosmos once Plus ends, so tick the sky actually shown.
        let honors = store.journeyHonors
        let shown = Sky.shown(store.settings.sky, milestonesReached: reached, policy: policy, journeyHonors: honors)
        ForEach(Sky.all + Sky.journeySkies(honors)) { sky in
            let available = sky.isAvailable(milestonesReached: reached, policy: policy)
            let chosen = shown.id == sky.id
            Button {
                if available {
                    store.settings.sky = sky.id
                    Haptics.shared.play(.toggle)
                } else if sky.isInPlus(policy) {
                    showPlus = true
                }
            } label: {
                HStack(spacing: 12) {
                    LinearGradient(colors: [sky.top, sky.bottom], startPoint: .top, endPoint: .bottom)
                        .overlay(RadialGradient(colors: [sky.glow.opacity(0.5), .clear], center: .topTrailing, startRadius: 2, endRadius: 30))
                        .frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.panelStroke))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(sky.name).foregroundStyle(.white)
                        if !available {
                            Text(sky.howToGet).font(.caption).foregroundStyle(.white.opacity(0.6))
                        }
                    }
                    Spacer()
                    if chosen {
                        Image(systemName: "checkmark").foregroundStyle(.tint)
                    } else if !available {
                        Image(systemName: "lock.fill").foregroundStyle(.white.opacity(0.4))
                    }
                }
            }
            .accessibilityLabel("\(sky.name)\(chosen ? ", chosen" : available ? "" : ", locked: \(sky.howToGet)")")
            .accessibilityIdentifier("sky-\(sky.id)")
        }
        .sheet(isPresented: $showPlus) {
            PlusView(reason: "PentaStellar Infinity adds three skies. Four more are earned with streaks, for everyone.")
                .presentationBackground(.ultraThinMaterial)
        }
    }
}
