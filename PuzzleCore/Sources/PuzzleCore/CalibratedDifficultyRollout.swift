/// A single default-off gate for the calibrated recipe. Ordinary peer modes
/// must agree on the same qualified catalogue before any gate is enabled.
public enum CalibratedDifficultyRollout {
    public static let localModesEnabled = false
    /// Local internal practice only; never authorizes a ranked provider.
    public static let leaguePreviewEnabled = false
}
