import Foundation
import PuzzleCore
import UIKit

/// The Messages app's door to the shared haptic vocabulary. The app's own service also plays
/// sounds and reads the save, neither of which an extension has; the boards only need `play`.
@MainActor
final class Haptics {
    static let shared = Haptics()

    private let player = SystemHapticPlayer()
    private var gate = HapticGate()

    func play(_ event: HapticEvent) {
        let spec = event.spec
        guard gate.admit(event, at: ProcessInfo.processInfo.systemUptime, spec: spec) else { return }
        player.play(event, pattern: UIAccessibility.isReduceMotionEnabled ? spec.reducedPattern : spec.pattern)
    }
}
