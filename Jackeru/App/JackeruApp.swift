import SwiftUI

@main
struct JackeruApp: App {
    @StateObject private var store = LibraryStore()
    @StateObject private var playback = PlaybackStore()
    @StateObject private var manualTemplates = ManualTemplateStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(playback)
                .environmentObject(manualTemplates)
                .preferredColorScheme(.dark)
        }
    }
}
