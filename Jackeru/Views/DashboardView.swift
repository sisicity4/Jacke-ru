import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: LibraryStore
    @EnvironmentObject private var playback: PlaybackStore
    let importAction: () -> Void

    private var recentAlbum: AlbumSummary? {
        store.albumSummaries.max(by: { $0.editedAt < $1.editedAt })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                hero
                workflowStrip

                if store.tracks.isEmpty {
                    emptyState
                } else {
                    metrics
                    recentAlbumSpotlight
                    incompleteSection
                    recentSection
                    duplicatesSection
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 30)
        }
        .navigationTitle("ジャケる")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    importAction()
                } label: {
                    Label("Import", systemImage: "square.and.arrow.down")
                }
            }
        }
    }

    private var hero: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 14) {
                Text("整える。並べる。")
                    .font(.system(.largeTitle, design: .serif, weight: .bold))
                    .foregroundStyle(.white)
                Text("ローカル音源の棚を静かに育てる。")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.7))
                Button(action: importAction) {
                    HStack(spacing: 10) {
                        Image(systemName: "folder.badge.plus")
                        Text("Files から追加")
                            .fontWeight(.semibold)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
            }
        }
    }

    private var workflowStrip: some View {
        HStack(spacing: 12) {
            QuickStartStepCard(symbol: "square.and.arrow.down", title: "取り込む", caption: "Files")
            QuickStartStepCard(symbol: "photo.on.rectangle", title: "埋める", caption: "Artwork")
            QuickStartStepCard(symbol: "square.grid.2x2", title: "並べる", caption: "Shelf")
        }
    }

    private var emptyState: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 12) {
                Text("最初の3手")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                VStack(spacing: 10) {
                    QuickStartRow(index: "1", title: "数曲読み込む", caption: "まずは 1 枚ぶんで十分")
                    QuickStartRow(index: "2", title: "ジャケットを揃える", caption: "抜けを埋めて完成へ")
                    QuickStartRow(index: "3", title: "棚で眺める", caption: "作品単位で見返す")
                }
            }
        }
    }

    private var metrics: some View {
        HStack(spacing: 12) {
            MetricCard(label: "Albums", value: "\(store.albumSummaries.count)", caption: "棚に並んでいる作品")
            MetricCard(label: "Artwork", value: "\(store.completedAlbums.count)", caption: "完成したアルバム")
        }
    }

    @ViewBuilder
    private var recentAlbumSpotlight: some View {
        if let recentAlbum {
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("Recently Touched")
                GlassPanel {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .top, spacing: 14) {
                            ArtworkTile(
                                title: recentAlbum.title,
                                subtitle: recentAlbum.artist,
                                artworkURL: artworkURL(for: recentAlbum.artworkPath),
                                compact: true
                            )
                            .frame(width: 132)

                            VStack(alignment: .leading, spacing: 10) {
                                Text("最近触った作品")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.6))
                                Text(recentAlbum.title)
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .lineLimit(2)
                                Text(recentAlbum.artist)
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.65))
                                    .lineLimit(1)
                                CompletionBar(rate: recentAlbum.completionRate, label: "Artwork coverage")
                            }
                        }

                        HStack(spacing: 10) {
                            Button {
                                togglePlayback(for: recentAlbum)
                            } label: {
                                Label(
                                    playback.isQueued(albumID: recentAlbum.id) && playback.isPlaying ? "一時停止" : "再生",
                                    systemImage: playback.isQueued(albumID: recentAlbum.id) && playback.isPlaying ? "pause.fill" : "play.fill"
                                )
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(Color.white, in: Capsule())
                                .foregroundStyle(.black)
                            }
                            .buttonStyle(.plain)

                            NavigationLink {
                                AlbumDetailView(albumID: recentAlbum.id)
                            } label: {
                                Label("開く", systemImage: "arrow.up.right.square")
                                    .font(.subheadline.weight(.medium))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(Color.white.opacity(0.1), in: Capsule())
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var incompleteSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Needs Artwork")
            ForEach(store.incompleteAlbums.prefix(4), id: \.id) { album in
                NavigationLink {
                    AlbumDetailView(albumID: album.id)
                } label: {
                    GlassPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .top, spacing: 14) {
                                ArtworkTile(
                                    title: album.title,
                                    subtitle: album.artist,
                                    artworkURL: artworkURL(for: album.artworkPath),
                                    compact: true
                                )
                                .frame(width: 140)

                                VStack(alignment: .leading, spacing: 10) {
                                    Text(album.missingArtworkCount == 0 ? "仕上げ済み" : "あと \(album.missingArtworkCount) 曲で完成")
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                    CompletionBar(rate: album.completionRate, label: "Artwork coverage")
                                    FlowLayout(items: album.issues.map(\.rawValue)) { item in
                                        IssueBadge(text: item)
                                    }
                                }
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Recent")
            ForEach(store.recentlyEditedTracks.prefix(5), id: \.id) { track in
                GlassPanel {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(track.tags.title)
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text("\(track.tags.artist.nonEmpty ?? "Unknown Artist") • \(track.tags.albumTitle.nonEmpty ?? "No Album")")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.65))
                        }
                        Spacer()
                        Button {
                            togglePlayback(for: track)
                        } label: {
                            Image(systemName: playback.isCurrent(trackID: track.id) && playback.isPlaying ? "pause.fill" : "play.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(width: 38, height: 38)
                                .background(Color.white.opacity(0.1), in: Circle())
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var duplicatesSection: some View {
        Group {
            if !store.duplicateIssues.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader("表記ゆれ候補")
                    ForEach(store.duplicateIssues) { issue in
                        GlassPanel {
                            Text(issue.message)
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.8))
                        }
                    }
                }
            }
        }
    }

    private func artworkURL(for relativePath: String?) -> URL? {
        relativePath.map { store.rootURL.appendingPathComponent($0) }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(.title3, design: .serif, weight: .semibold))
            .foregroundStyle(.white)
    }

    private func togglePlayback(for album: AlbumSummary) {
        guard let firstTrack = album.tracks.first else { return }
        if playback.isQueued(albumID: album.id) {
            playback.togglePlayback()
        } else {
            playback.play(album: album, startingAt: firstTrack, libraryRoot: store.rootURL)
        }
    }

    private func togglePlayback(for track: MusicTrack) {
        if playback.isCurrent(trackID: track.id) {
            playback.togglePlayback()
        } else {
            playback.play(track: track, libraryRoot: store.rootURL)
        }
    }
}
