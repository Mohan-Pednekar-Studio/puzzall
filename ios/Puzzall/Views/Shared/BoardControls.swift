import SwiftUI

// Controls shared with the Messages app, which compiles this file too.

struct ToolButton: View {
    let title: String
    let symbol: String
    var tint: Color
    var isOn = false
    var costSeconds = 0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.title3)
                Text(costSeconds > 0 ? "\(title) +\(costSeconds)s" : title)
                    .font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(isOn ? tint.opacity(0.35) : Theme.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(isOn ? tint : Theme.panelStroke))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(costSeconds > 0 ? "\(title), adds \(costSeconds) \(costSeconds == 1 ? "second" : "seconds")" : title)
        .accessibilityIdentifier("game-tool-\(title.lowercased())")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
