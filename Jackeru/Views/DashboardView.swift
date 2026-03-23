import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: LibraryStore
    @EnvironmentObject private var playback: PlaybackStore
    @EnvironmentObject private var manualTemplates: ManualTemplateStore
    let importAction: () -> Void
    @State private var selectedTemplate: CollectionTemplate?
    @State private var editingTemplateKind: CollectionTemplateKind?

    private var recentAlbum: AlbumSummary? {
        store.albumSummaries.max(by: { $0.editedAt < $1.editedAt })
    }

    private var collectionTemplates: [CollectionTemplate] {
        CollectionTemplate.build(from: store.albumSummaries) + manualTemplates.templates(from: store.albumSummaries)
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
                    templateSection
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
                    Label("取り込む", systemImage: "square.and.arrow.down")
                }
            }
        }
        .sheet(item: $selectedTemplate) { template in
            CollectionTemplateSheet(template: template, rootURL: store.rootURL)
        }
        .sheet(item: $editingTemplateKind) { kind in
            TemplateSelectionSheet(kind: kind, albums: store.albumSummaries)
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
            QuickStartStepCard(symbol: "photo.on.rectangle", title: "埋める", caption: "画像")
            QuickStartStepCard(symbol: "square.grid.2x2", title: "並べる", caption: "棚")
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
            MetricCard(label: "作品数", value: "\(store.albumSummaries.count)", caption: "棚に並んでいる作品")
            MetricCard(label: "完成", value: "\(store.completedAlbums.count)", caption: "仕上がったアルバム")
        }
    }

    @ViewBuilder
    private var templateSection: some View {
        if !collectionTemplates.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("テンプレート")
                ForEach(collectionTemplates) { template in
                    CollectionTemplateCard(
                        template: template,
                        rootURL: store.rootURL,
                        openTemplate: { selectedTemplate = template },
                        editTemplate: template.kind.selectionLimit == nil ? nil : {
                            editingTemplateKind = template.kind
                        }
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var recentAlbumSpotlight: some View {
        if let recentAlbum {
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("最近触った作品")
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
                                CompletionBar(rate: recentAlbum.completionRate, label: "アートワーク完成度")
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
            sectionHeader("未完成の作品")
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
                                    CompletionBar(rate: album.completionRate, label: "アートワーク完成度")
                                    FlowLayout(items: album.issues.map(\.label)) { item in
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
            sectionHeader("最近編集した曲")
            ForEach(store.recentlyEditedTracks.prefix(5), id: \.id) { track in
                GlassPanel {
                    HStack(spacing: 14) {
                        NavigationLink {
                            AlbumDetailView(albumID: track.albumGroupingKey)
                        } label: {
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
                        .buttonStyle(.plain)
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
