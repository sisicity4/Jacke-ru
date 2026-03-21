import SwiftUI

@main
struct JackeruApp: App {
    @StateObject private var store = LibraryStore()
    @StateObject private var playback = PlaybackStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(playback)
                .preferredColorScheme(.dark)
        }
    }
}
