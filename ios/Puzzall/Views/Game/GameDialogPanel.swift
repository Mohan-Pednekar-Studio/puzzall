import PuzzallKit
import SwiftUI

/// App-owned gameplay choices. System purchases and permissions remain system UI.
struct GameDialogPanel<Content: View>: View {
    let title: String
    let symbol: String
    var tint: Color = .purple
    var identifier = "game-dialog"
    var pending = false
    let close: () -> Void
    let content: Content
    init(title: String, symbol: String, tint: Color = .purple, identifier: String = "game-dialog",
         pending: Bool = false, close: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.title = title; self.symbol = symbol; self.tint = tint; self.identifier = identifier
        self.pending = pending; self.close = close; self.content = content()
    }
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var height: CGFloat = 380

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ZStack(alignment: .topTrailing) {
                    VStack(spacing: 6) {
                        Image(systemName: symbol).font(.title).foregroundStyle(tint)
                            .accessibilityHidden(true)
                        Text(title).font(.title3.bold()).multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                    }.frame(maxWidth: .infinity).padding(.horizontal, 44)
                    Button(action: close) {
                        Image(systemName: "xmark").font(.subheadline.weight(.semibold))
                            .frame(width: 44, height: 44)
                    }.buttonStyle(.plain).disabled(pending)
                        .accessibilityLabel("Close").accessibilityIdentifier("sheet-close")
                }
                content
            }
            .padding(20).frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(.white)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(max(240, min(620, height + 16))), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground {
            LinearGradient(colors: [Color(red: 0.18, green: 0.12, blue: 0.32),
                                    Color(red: 0.055, green: 0.04, blue: 0.13)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .interactiveDismissDisabled(pending)
        .accessibilityIdentifier(identifier)
    }
}

struct GameDialogAction: View {
    let title: String
    var symbol: String? = nil
    var tint: Color = .purple
    var primary = true
    var enabled = true
    var identifier: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(title).fixedSize(horizontal: false, vertical: true)
            }.font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.vertical, 3)
                .background(tint.opacity(primary ? 0.37 : 0.08), in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(tint.opacity(primary ? 0.65 : 0.25)))
        }
        .buttonStyle(.plain).disabled(!enabled)
        .opacity(enabled ? 1 : 0.55)
        .accessibilityIdentifier(identifier ?? title)
    }
}

/// Shared read-only balance presentation. Transfer remains an explicit action.
struct PhotonBalanceCards: View {
    let bank: TokenBank
    let now: Date
    let ready: Bool
    var coreID = "shortfall-core"
    var nextID = "shortfall-next"
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        layout {
            VStack(alignment: .leading, spacing: 8) {
                Label("Core", systemImage: "sun.max.fill").foregroundStyle(.yellow).font(.caption.bold())
                Text(ready ? "\(bank.stored)/\(bank.capacity)" : "—")
                    .font(.title2.bold().monospacedDigit())
                    .accessibilityLabel(ready ? "Core, \(bank.stored) of \(bank.capacity)" : "Core unavailable")
                    .accessibilityIdentifier(coreID)
                if ready {
                    if bank.capacity <= 10 {
                        HStack(spacing: 2) {
                            ForEach(0..<max(0, bank.capacity), id: \.self) { i in
                                Capsule().fill(i < bank.stored ? Color.yellow : Color.white.opacity(0.14))
                                    .frame(height: 8)
                            }
                        }.accessibilityHidden(true)
                    } else {
                        ProgressView(value: min(1, Double(bank.stored) / Double(max(1, bank.capacity))))
                            .tint(.yellow).accessibilityHidden(true)
                    }
                    if let refill = PhotonRefillReadout(bank: bank, now: now) {
                        ProgressView(value: refill.fraction).tint(.yellow).accessibilityHidden(true)
                        Text(refill.compact).font(.caption.monospacedDigit())
                            .accessibilityLabel(refill.spoken).accessibilityIdentifier(nextID)
                    } else { Text("Full").font(.caption) }
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
                .padding(12).background(.yellow.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.yellow.opacity(0.27)))
            VStack(alignment: .leading, spacing: 8) {
                Label("Vault", systemImage: "cube.fill").foregroundStyle(.cyan).font(.caption.bold())
                Text(ready ? "\(bank.reserve)" : "—").font(.title2.bold().monospacedDigit())
                    .accessibilityLabel(ready ? "Vault, \(bank.reserve) Photons" : "Vault unavailable")
                    .accessibilityIdentifier("shortfall-vault")
                Text("Stored reserve").font(.caption).foregroundStyle(.white.opacity(0.73))
            }.frame(maxWidth: .infinity, alignment: .leading)
                .padding(12).background(.cyan.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.cyan.opacity(0.27)))
        }
    }
}


/// A presentation callback owns exactly one flight. Finishing is reserved
/// synchronously before dismissal and remains reserved through async credit.
struct GameDialogFlightGate {
    private(set) var id: UUID?
    private var finishing = false
    var busy: Bool { id != nil }
    init() {}

    mutating func begin(_ newID: UUID) -> Bool {
        guard id == nil else { return false }
        id = newID; finishing = false
        return true
    }

    mutating func beginFinish(_ candidate: UUID) -> Bool {
        guard id == candidate, !finishing else { return false }
        finishing = true
        return true
    }

    func owns(_ candidate: UUID) -> Bool { id == candidate }

    mutating func end(_ candidate: UUID) {
        guard id == candidate else { return }
        id = nil; finishing = false
    }
}
