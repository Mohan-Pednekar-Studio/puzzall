import Foundation

/// Layout decisions depend on the current window's usable size, not on a device
/// model or interface orientation. Keeping these calculations platform-neutral
/// lets the geometry boundaries be tested without a simulator.
public enum AdaptiveDisplayLayout {
    public static let railWidth: Double = 80
    public static let gutter: Double = 24
    /// The narrowest window that can hold two useful columns.
    public static let columnsMinimumWidth: Double = 700
    /// The widest a pushed page of columns grows before it centres.
    public static let widePageWidth: Double = 1180

    /// Whether pages of cards and lists pair into two columns. A portrait tablet is wide enough
    /// for that, though its boards still sit above their controls (see `usesSideBySide`).
    public static func usesColumns(width: Double, accessibility: Bool = false) -> Bool {
        !accessibility && width.isFinite && width >= columnsMinimumWidth
    }

    /// The largest a game board grows.
    public static func boardLimit(tablet: Bool) -> Double { tablet ? 840 : 640 }

    /// The widest the daily orbit grows: phones keep their size, tall wide windows get a bigger ring.
    public static func orbitLimit(columns: Bool, room: Double) -> Double {
        guard columns, room.isFinite else { return 420 }
        return min(max(room * 0.55, 420), 560)
    }

    public static func usesSideBySide(width: Double, height: Double, accessibility: Bool = false) -> Bool {
        !accessibility && width.isFinite && height.isFinite && width >= columnsMinimumWidth && height > 0 && width >= height * 1.12
    }

    /// Reserve the side navigation width when aligning the gutter with the
    /// centre of the complete window. The two panels stay useful at every size.
    public static func paneWidths(width: Double, rail: Double = 0, railOnLeading: Bool = false,
                                  leadingFraction: Double = 0.5) -> (leading: Double, trailing: Double) {
        let usable = width.isFinite ? max(0, width - gutter) : 0
        let fraction = min(0.65, max(0.35, leadingFraction))
        let correction = rail.isFinite ? (railOnLeading ? -rail : rail) / 2 : 0
        let leading = min(usable * 0.65, max(usable * 0.35, usable * fraction + correction))
        return (leading, usable - leading)
    }

    /// Reflow the same ordered buttons rather than shrink their touch targets.
    /// Compact portrait preserves the existing single-row pad where it fits.
    public static func numberColumns(symbols: Int, wide: Bool, height: Double) -> Int {
        guard symbols > 0 else { return 1 }
        if wide && height >= 380 {
            if symbols <= 9 { return min(3, symbols) }
            if symbols <= 16 { return 4 }
            return 5
        }
        if wide { return min(symbols, symbols <= 9 ? 5 : 9) }
        return symbols > 16 ? 9 : (symbols > 9 ? 8 : symbols)
    }
}
