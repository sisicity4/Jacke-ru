import SwiftUI

struct LibraryShelfView: View {
    @EnvironmentObject private var store: LibraryStore
    @EnvironmentObject private var playback: PlaybackStore
    @State private var query = ""
    @State private var filter: ShelfFilter = .all

    private let columns = [
        GridItem(.adaptive(minimum: 155), spacing: 18)
    ]

    private var albums: [AlbumSummary] {
        store.filteredAlbums(query: query, filter: filter)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Picker("Filter", selection: $filter) {
                    ForEach(ShelfFilter.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                if albums.isEmpty {
                    GlassPanel {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(store.albumSummaries.isEmpty ? "まだ棚に作品がありません。" : "条件に合う作品が見つかりません。")
                                .font(.headline)
                                .foregroundStyle(AppPalette.textPrimary)
                            Text(store.albumSummaries.isEmpty ? "Home から音源を取り込むと、ここにアルバムが並びます。" : "検索語かフィルタを変えると、別の作品が見つかるかもしれません。")
                                .font(.subheadline)
                                .foregroundStyle(AppPalette.textSecondary)
                            if !store.albumSummaries.isEmpty {
                                Button("検索条件をリセット") {
                                    query = ""
                                    filter = .all
                                }
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(AppPalette.muted, in: Capsule())
                                .foregroundStyle(AppPalette.textPrimary)
                                .buttonStyle(.plain)
                            }
                        }
                    }
                } else {
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(albums, id: \.id) { album in
                            ZStack(alignment: .bottomTrailing) {
                                NavigationLink {
                                    AlbumDetailView(albumID: album.id)
                                } label: {
                                    ArtworkTile(
                                        title: album.title,
                                        subtitle: album.artist,
                                        artworkURL: album.artworkPath.map { store.rootURL.appendingPathComponent($0) }
                                    )
                                    .overlay(alignment: .topLeading) {
                                        if playback.isQueued(albumID: album.id) {
                                            Image(systemName: playback.isPlaying(albumID: album.id) ? "speaker.wave.2.fill" : "pause.circle.fill")
                                                .font(.caption.weight(.semibold))
                                                .padding(8)
                                                .background(AppPalette.controlBackground, in: Circle())
                                                .padding(10)
                                                .foregroundStyle(AppPalette.textPrimary)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)

                                Button {
                                    togglePlayback(for: album)
                                } label: {
                                    Image(systemName: playback.isQueued(albumID: album.id) && playback.isPlaying ? "pause.fill" : "play.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .frame(width: 40, height: 40)
                                        .background(AppPalette.controlBackground, in: Circle())
                                        .overlay(Circle().stroke(AppPalette.border, lineWidth: 1))
                                        .foregroundStyle(AppPalette.textPrimary)
                                }
                                .buttonStyle(.plain)
                                .padding(12)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle("棚")
        .searchable(text: $query, prompt: "アルバム / アーティスト / 曲名")
    }

    private func togglePlayback(for album: AlbumSummary) {
        guard let firstTrack = album.tracks.first else { return }
        if playback.isQueued(albumID: album.id) {
            playback.togglePlayback()
        } else {
            playback.play(album: album, startingAt: firstTrack, libraryRoot: store.rootURL)
        }
    }
}
