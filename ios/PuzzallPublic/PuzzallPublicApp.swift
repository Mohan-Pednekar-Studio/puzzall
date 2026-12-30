import SwiftUI

/// A separate provider-free public target. No full ProgressStore, delegate,
/// StoreKit, Game Center, ads, SharePlay, cloud or companion startup is mounted.
@main @MainActor
struct PuzzallPublicApp: App {
    @State private var store: PublicSoloStore?
    init() {
        _store = State(initialValue: PublicReleaseProfile.load() == nil ? nil : PublicSoloStore())
    }
    var body: some Scene {
        WindowGroup {
            if let store { PublicSoloRoot(store: store).preferredColorScheme(.dark) }
            else {
                ContentUnavailableView("Public game unavailable", systemImage: "exclamationmark.shield", description: Text("The installed release profile could not be verified."))
            }
        }
    }
}
