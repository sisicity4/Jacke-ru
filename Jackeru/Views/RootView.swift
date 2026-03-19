import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @EnvironmentObject private var store: LibraryStore
    @State private var isImportingFiles = false

    var body: some View {
        ZStack {
            StudioBackground()

            TabView {
                NavigationStack {
                    DashboardView(importAction: { isImportingFiles = true })
                }
                .tabItem {
                    Label("Home", systemImage: "circle.grid.2x2.fill")
                }

                NavigationStack {
                    LibraryShelfView()
                }
                .tabItem {
                    Label("Shelf", systemImage: "square.grid.2x2")
                }

                NavigationStack {
                    ArtworkInboxView()
                }
                .tabItem {
                    Label("Artwork", systemImage: "photo.stack")
                }
            }
            .tint(.white)
        }
        .fileImporter(
            isPresented: $isImportingFiles,
            allowedContentTypes: AudioImportService.supportedTypes,
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case let .success(urls):
                Task {
                    await store.importAudio(from: urls)
                }
            case let .failure(error):
                store.lastError = error.localizedDescription
            }
        }
        .overlay(alignment: .top) {
            if let banner = store.bannerMessage {
                BannerView(text: banner)
                    .padding(.top, 10)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task {
                        try? await Task.sleep(for: .seconds(2))
                        store.clearBanner()
                    }
            }
        }
        .alert("Error", isPresented: Binding(
            get: { store.lastError != nil },
            set: { _ in store.clearError() }
        )) {
            Button("OK", role: .cancel) {
                store.clearError()
            }
        } message: {
            Text(store.lastError ?? "")
        }
    }
}

