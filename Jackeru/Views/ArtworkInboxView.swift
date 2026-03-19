import SwiftUI

struct ArtworkInboxView: View {
    @EnvironmentObject private var store: LibraryStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if store.incompleteAlbums.isEmpty {
                    GlassPanel {
                        Text("未設定アートワークのアルバムはありません。")
                            .font(.headline)
                            .foregroundStyle(.white)
                    }
                } else {
                    ForEach(store.incompleteAlbums, id: \.id) { album in
                        NavigationLink {
                            AlbumDetailView(albumID: album.id)
                        } label: {
                            GlassPanel {
                                HStack(alignment: .top, spacing: 14) {
                                    ArtworkTile(
                                        title: album.title,
                                        subtitle: album.artist,
                                        artworkURL: album.artworkPath.map { store.rootURL.appendingPathComponent($0) },
                                        compact: true
                                    )
                                    .frame(width: 140)

                                    VStack(alignment: .leading, spacing: 10) {
                                        Text(album.title)
                                            .font(.headline)
                                            .foregroundStyle(.white)
                                        Text(album.artist)
                                            .font(.subheadline)
                                            .foregroundStyle(.white.opacity(0.65))
                                        CompletionBar(
                                            rate: album.completionRate,
                                            label: "あと \(album.missingArtworkCount) 曲で完成"
                                        )
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle("Artwork Inbox")
    }
}

