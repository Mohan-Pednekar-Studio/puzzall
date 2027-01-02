import SwiftUI

/// First-class Mac and Vision targets. The same released solo UI and reducer
/// are reused rather than introducing a second game engine or provider account.
@main @MainActor
struct PuzzallWindowedApp: App {
    #if PUZZALL_DEV_MODE
    @State private var store = PublicSoloStore(windowedPractice:true,internalPreview:true)
    #else
    @State private var store = PublicSoloStore(windowedPractice:true)
    #endif

    var body: some Scene {
        #if os(macOS)
        // A single ordinary reusable window avoids competing independent
        // selection states editing the same local practice file.
        Window("Puzzall", id: "practice") {
            root
                .frame(minWidth: 420, minHeight: 460)
        }
        .defaultSize(width: 1080, height: 780)
        .windowResizability(.contentMinSize)
        #elseif os(visionOS)
        // Keep the dense puzzle grid comfortable for gaze targeting; this is
        // an ordinary system window, not an immersive volume.
        WindowGroup {
            root
                .frame(minWidth: 860, minHeight: 700)
        }
        .defaultSize(width: 1280, height: 900)
        .windowResizability(.contentMinSize)
        #endif
    }

    private var root: some View {
        PublicSoloRoot(store: store, windowedPractice: true)
            .preferredColorScheme(.dark)
    }
}
