import SwiftUI

struct LibraryShelfView: View {
    @EnvironmentObject private var store: LibraryStore
    @EnvironmentObject private var playback: PlaybackStore
    @State private var query = ""
    @State private var filter: ShelfFilter = .all

    private let columns = [
        GridItem(.adaptive(minimum: 155), spacing: 18)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Picker("Filter", selection: $filter) {
                    ForEach(ShelfFilter.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(store.filteredAlbums(query: query, filter: filter), id: \.id) { album in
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
                                            .background(.thinMaterial, in: Circle())
                                            .padding(10)
                                            .foregroundStyle(.white)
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
                                    .background(.ultraThinMaterial, in: Circle())
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                            .padding(12)
                        }
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle("Shelf")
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
