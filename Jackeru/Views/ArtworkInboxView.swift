import SwiftUI

struct ArtworkInboxView: View {
    @EnvironmentObject private var store: LibraryStore
    @EnvironmentObject private var playback: PlaybackStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if store.incompleteAlbums.isEmpty {
                    GlassPanel {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(store.tracks.isEmpty ? "まだ音源がありません。" : "未設定アートワークのアルバムはありません。")
                                .font(.headline)
                                .foregroundStyle(AppPalette.textPrimary)
                            Text(store.tracks.isEmpty ? "Home から Files を追加すると、ここに未完成アルバムが並びます。" : "いま見えているアルバムは、ひとまずアートワーク整理が済んでいます。")
                                .font(.subheadline)
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                    }
                } else {
                    ForEach(store.incompleteAlbums, id: \.id) { album in
                        GlassPanel {
                            VStack(alignment: .leading, spacing: 14) {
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
                                            .foregroundStyle(AppPalette.textPrimary)
                                        Text(album.artist)
                                            .font(.subheadline)
                                            .foregroundStyle(AppPalette.textSecondary)
                                        CompletionBar(
                                            rate: album.completionRate,
                                            label: "あと \(album.missingArtworkCount) 曲で完成"
                                        )
                                    }
                                }

                                HStack(spacing: 10) {
                                    NavigationLink {
                                        AlbumDetailView(albumID: album.id)
                                    } label: {
                                        Label("整える", systemImage: "square.and.pencil")
                                            .font(.subheadline.weight(.semibold))
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 10)
                                            .background(AppPalette.accent, in: Capsule())
                                            .foregroundStyle(AppPalette.onAccent)
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        togglePlayback(for: album)
                                    } label: {
                                        Label(
                                            playback.isQueued(albumID: album.id) && playback.isPlaying ? "一時停止" : "再生",
                                            systemImage: playback.isQueued(albumID: album.id) && playback.isPlaying ? "pause.fill" : "play.fill"
                                        )
                                        .font(.subheadline.weight(.medium))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .background(AppPalette.muted, in: Capsule())
                                        .foregroundStyle(AppPalette.textPrimary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle("アートワーク")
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
