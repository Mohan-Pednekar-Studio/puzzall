import PuzzleCore
import SwiftUI

/// Odyssey's colour, shared with Expedition.
let odysseyTint = Color(red: 0.62, green: 0.50, blue: 1.0)

/// The Eternity entrance opens the same three-plan comparison as Infinity.
struct OdysseyView: View {
    var reason: String?
    var body: some View { MembershipComparisonView(reason: reason, entry: .eternity) }
}
