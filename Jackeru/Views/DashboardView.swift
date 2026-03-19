import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: LibraryStore
    let importAction: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                hero

                if store.tracks.isEmpty {
                    emptyState
                } else {
                    metrics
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
                Text("Own your music beautifully.")
                    .font(.system(.largeTitle, design: .serif, weight: .bold))
                    .foregroundStyle(.white)
                Text("ローカル音源を整え、アルバムとして完成させる。主役は再生ではなく、作品として持つ感覚です。")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.7))
                Button(action: importAction) {
                    HStack(spacing: 10) {
                        Image(systemName: "folder.badge.plus")
                        Text("Files から読み込む")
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

    private var emptyState: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 12) {
                Text("最初にやること")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                Text("1. Files から音源を取り込む  2. Artwork Inbox で未設定を埋める  3. Shelf で完成したアルバムを眺める")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.72))
            }
        }
    }

    private var metrics: some View {
        HStack(spacing: 12) {
            MetricCard(label: "Albums", value: "\(store.albumSummaries.count)", caption: "棚に並んでいる作品")
            MetricCard(label: "Artwork", value: "\(store.completedAlbums.count)", caption: "完成したアルバム")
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
                    VStack(alignment: .leading, spacing: 6) {
                        Text(track.tags.title)
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("\(track.tags.artist.nonEmpty ?? "Unknown Artist") • \(track.tags.albumTitle.nonEmpty ?? "No Album")")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.65))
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
}
