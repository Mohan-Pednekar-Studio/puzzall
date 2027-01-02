import SwiftUI

extension View {
    /// Lights the cell being looked at (Vision Pro, where the iPad app runs as it is) or pointed
    /// at (iPad). The board's own gesture still takes the tap. Looking or pointing: no haptic.
    func boardHover(cornerRadius: CGFloat) -> some View {
        #if os(macOS)
        // The Mac pointer/click remains native. No UIKit hover platter or haptic.
        self
        #else
        contentShape(.hoverEffect, RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .hoverEffect(.highlight)
        #endif
    }
}
