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
            VStack(alignment: .leading, spacing: 24) {
                summarySection

                if store.tracks.isEmpty {
                    emptyState
                } else {
                    actionSection
                    incompleteSection
                    recentAlbumSection
                    recentSection
                    templateSection
                    duplicatesSection
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 30)
        }
        .navigationTitle("ホーム")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    importAction()
                } label: {
                    Label("追加", systemImage: "plus")
                }
                .foregroundStyle(AppPalette.textPrimary)
            }
        }
        .sheet(item: $selectedTemplate) { template in
            CollectionTemplateSheet(template: template, rootURL: store.rootURL)
        }
        .sheet(item: $editingTemplateKind) { kind in
            TemplateSelectionSheet(kind: kind, albums: store.albumSummaries)
        }
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "状態")
            HStack(spacing: 12) {
                MetricCard(label: "作品", value: "\(store.albumSummaries.count)", caption: "ライブラリ")
                MetricCard(label: "完成", value: "\(store.completedAlbums.count)", caption: "アートワーク完了")
            }
            HStack(spacing: 12) {
                MetricCard(label: "未完成", value: "\(store.incompleteAlbums.count)", caption: "対応待ち")
                MetricCard(label: "最近編集", value: "\(store.recentlyEditedTracks.prefix(5).count)", caption: "直近の変更")
            }
        }
    }

    private var actionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "操作")
            GlassPanel {
                VStack(alignment: .leading, spacing: 14) {
                    Button(action: importAction) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("音源を追加")
                                    .font(.headline)
                                    .foregroundStyle(AppPalette.textPrimary)
                                Text("Files から読み込む")
                                    .font(.subheadline)
                                    .foregroundStyle(AppPalette.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "plus")
                                .foregroundStyle(AppPalette.textPrimary)
                        }
                    }
                    .buttonStyle(.plain)

                    Divider()

                    VStack(spacing: 10) {
                        QuickStartRow(index: "1", title: "数曲読み込む", caption: "最初は 1 枚ぶんで十分")
                        QuickStartRow(index: "2", title: "未完成を確認", caption: "アートワークの抜けを埋める")
                        QuickStartRow(index: "3", title: "棚に戻る", caption: "作品単位で見返す")
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 10) {
                Text("ライブラリは空です")
                    .font(.headline)
                    .foregroundStyle(AppPalette.textPrimary)
                Text("音源を読み込むと、状態と作品がここに並びます。")
                    .font(.subheadline)
                    .foregroundStyle(AppPalette.textSecondary)
                Button(action: importAction) {
                    Text("Files から読み込む")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(AppPalette.accent, in: Capsule())
                        .foregroundStyle(AppPalette.onAccent)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var templateSection: some View {
        if !collectionTemplates.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "テンプレート")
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
    private var recentAlbumSection: some View {
        if let recentAlbum {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "最近触った作品")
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

                            VStack(alignment: .leading, spacing: 8) {
                                Text(recentAlbum.title)
                                    .font(.headline)
                                    .foregroundStyle(AppPalette.textPrimary)
                                    .lineLimit(2)
                                Text(recentAlbum.artist)
                                    .font(.subheadline)
                                    .foregroundStyle(AppPalette.textSecondary)
                                    .lineLimit(1)
                                CompletionBar(rate: recentAlbum.completionRate, label: "完成度")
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
                                .background(AppPalette.accent, in: Capsule())
                                .foregroundStyle(AppPalette.onAccent)
                            }
                            .buttonStyle(.plain)

                            NavigationLink {
                                AlbumDetailView(albumID: recentAlbum.id)
                            } label: {
                                Text("開く")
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

    private var incompleteSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "要対応", trailing: "\(store.incompleteAlbums.count) 件")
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
                                .frame(width: 132)

                                VStack(alignment: .leading, spacing: 8) {
                                    Text(album.title)
                                        .font(.headline)
                                        .foregroundStyle(AppPalette.textPrimary)
                                    Text(album.artist)
                                        .font(.subheadline)
                                        .foregroundStyle(AppPalette.textSecondary)
                                    CompletionBar(rate: album.completionRate, label: "残り \(album.missingArtworkCount) 曲")
                                    if !album.issues.isEmpty {
                                        FlowLayout(items: album.issues.map(\.label)) { item in
                                            IssueBadge(text: item)
                                        }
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
            SectionHeader(title: "最近編集した曲")
            ForEach(store.recentlyEditedTracks.prefix(5), id: \.id) { track in
                GlassPanel {
                    HStack(spacing: 14) {
                        NavigationLink {
                            AlbumDetailView(albumID: track.albumGroupingKey)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(track.tags.title)
                                    .font(.headline)
                                    .foregroundStyle(AppPalette.textPrimary)
                                Text("\(track.tags.artist.nonEmpty ?? "Unknown Artist") • \(track.tags.albumTitle.nonEmpty ?? "No Album")")
                                    .font(.subheadline)
                                    .foregroundStyle(AppPalette.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)

                        Button {
                            togglePlayback(for: track)
                        } label: {
                            Image(systemName: playback.isCurrent(trackID: track.id) && playback.isPlaying ? "pause.fill" : "play.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(width: 38, height: 38)
                                .background(AppPalette.muted, in: Circle())
                                .foregroundStyle(AppPalette.textPrimary)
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
                    SectionHeader(title: "表記ゆれ候補")
                    ForEach(store.duplicateIssues) { issue in
                        GlassPanel {
                            Text(issue.message)
                                .font(.subheadline)
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                    }
                }
            }
        }
    }

    private func artworkURL(for relativePath: String?) -> URL? {
        relativePath.map { store.rootURL.appendingPathComponent($0) }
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
