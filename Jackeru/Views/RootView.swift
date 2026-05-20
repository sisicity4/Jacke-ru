import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @EnvironmentObject private var store: LibraryStore
    @EnvironmentObject private var playback: PlaybackStore
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var isImportingFiles = false
    @State private var isShowingOnboarding = false
    @State private var selectedTab: RootTab = .home
    @State private var homePath: [AppRoute] = []
    @State private var shelfPath: [AppRoute] = []
    @State private var artworkPath: [AppRoute] = []
    @State private var editingTrack: TrackEditorRoute?

    var body: some View {
        ZStack {
            StudioBackground()

            TabView(selection: $selectedTab) {
                NavigationStack(path: $homePath) {
                    DashboardView(importAction: { isImportingFiles = true })
                        .navigationDestination(for: AppRoute.self, destination: destination(for:))
                }
                .tag(RootTab.home)
                .tabItem {
                    Label("ホーム", systemImage: "circle.grid.2x2.fill")
                }

                NavigationStack(path: $shelfPath) {
                    LibraryShelfView()
                        .navigationDestination(for: AppRoute.self, destination: destination(for:))
                }
                .tag(RootTab.shelf)
                .tabItem {
                    Label("棚", systemImage: "square.grid.2x2")
                }

                NavigationStack(path: $artworkPath) {
                    ArtworkInboxView()
                        .navigationDestination(for: AppRoute.self, destination: destination(for:))
                }
                .tag(RootTab.artwork)
                .tabItem {
                    Label("アートワーク", systemImage: "photo.stack")
                }
            }
            .tint(AppPalette.textPrimary)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if playback.currentItem != nil {
                MiniPlayerBar {
                    playback.presentNowPlaying()
                }
            }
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
        .alert("エラー", isPresented: Binding(
            get: { combinedErrorMessage != nil },
            set: { _ in
                store.clearError()
                playback.clearError()
            }
        )) {
            Button("OK", role: .cancel) {
                store.clearError()
                playback.clearError()
            }
        } message: {
            Text(combinedErrorMessage ?? "")
        }
        .fullScreenCover(isPresented: $isShowingOnboarding) {
            OnboardingView(
                startImport: {
                    hasSeenOnboarding = true
                    isShowingOnboarding = false
                    selectedTab = .home
                    Task {
                        try? await Task.sleep(for: .milliseconds(250))
                        isImportingFiles = true
                    }
                },
                finish: {
                    hasSeenOnboarding = true
                    isShowingOnboarding = false
                }
            )
        }
        .sheet(isPresented: $playback.isPresentingNowPlaying) {
            NowPlayingSheet { albumID in
                openAlbumAfterNowPlayingDismisses(albumID)
            } editTrack: { trackID in
                openTrackEditorAfterNowPlayingDismisses(trackID)
            }
            .environmentObject(playback)
        }
        .sheet(item: $editingTrack) { route in
            TrackEditorView(trackID: route.id)
        }
        .task {
            if !hasSeenOnboarding {
                isShowingOnboarding = true
            }
        }
    }

    private var combinedErrorMessage: String? {
        store.lastError ?? playback.lastError
    }

    @ViewBuilder
    private func destination(for route: AppRoute) -> some View {
        switch route {
        case let .album(albumID):
            AlbumDetailView(albumID: albumID)
        }
    }

    private func openAlbum(_ albumID: String) {
        selectedTab = .shelf
        homePath = []
        artworkPath = []
        shelfPath = [.album(albumID)]
    }

    private func openAlbumAfterNowPlayingDismisses(_ albumID: String) {
        playback.dismissNowPlaying()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            openAlbum(albumID)
        }
    }

    private func openTrackEditorAfterNowPlayingDismisses(_ trackID: UUID) {
        playback.dismissNowPlaying()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            editingTrack = TrackEditorRoute(id: trackID)
        }
    }
}

private enum RootTab {
    case home
    case shelf
    case artwork
}

private enum AppRoute: Hashable {
    case album(String)
}

private struct TrackEditorRoute: Identifiable {
    let id: UUID
}
