import PhotosUI
import SwiftUI

struct AlbumDetailView: View {
    @EnvironmentObject private var store: LibraryStore
    @EnvironmentObject private var playback: PlaybackStore
    let albumID: String

    @State private var selectedTrack: MusicTrack?
    @State private var photoItem: PhotosPickerItem?
    @State private var isImageImporterPresented = false
    @State private var isShowingBatchEdit = false

    private var album: AlbumSummary? {
        store.album(id: albumID)
    }

    var body: some View {
        content
            .navigationTitle(album?.title ?? "作品")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selectedTrack) { track in
                TrackEditorView(trackID: track.id)
            }
            .onChange(of: photoItem) { _, newValue in
                guard let newValue else { return }
                Task {
                    if let data = try? await newValue.loadTransferable(type: Data.self) {
                        await applyArtworkToAlbum(data)
                    }
                }
            }
            .fileImporter(
                isPresented: $isImageImporterPresented,
                allowedContentTypes: [.image],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case let .success(urls):
                    guard let url = urls.first else { return }
                    let accessing = url.startAccessingSecurityScopedResource()
                    defer {
                        if accessing {
                            url.stopAccessingSecurityScopedResource()
                        }
                    }
                    if let data = try? Data(contentsOf: url) {
                        Task { await applyArtworkToAlbum(data) }
                    }
                case let .failure(error):
                    store.lastError = error.localizedDescription
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingBatchEdit = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    albumMenu
                }
            }
            .sheet(isPresented: $isShowingBatchEdit) {
                BatchEditView(albumID: albumID)
            }
    }

    @ViewBuilder
    private var content: some View {
        if let album {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    albumHeader(album)
                    trackList(album)
                }
                .padding(20)
            }
        } else {
            Text("アルバムが見つかりません。")
                .foregroundStyle(AppPalette.textPrimary)
        }
    }

    private var albumMenu: some View {
        Menu {
            PhotosPicker(selection: $photoItem, matching: .images) {
                Label("写真から追加", systemImage: "photo.on.rectangle")
            }
            Button {
                isImageImporterPresented = true
            } label: {
                Label("Files から追加", systemImage: "folder")
            }
            Button {
                Task {
                    do {
                        let data = try store.imageFromClipboardData()
                        await applyArtworkToAlbum(data)
                    } catch {
                        store.lastError = error.localizedDescription
                    }
                }
            } label: {
                Label("クリップボードから追加", systemImage: "doc.on.clipboard")
            }
        } label: {
            Image(systemName: "photo.badge.plus")
        }
    }

    private func albumHeader(_ album: AlbumSummary) -> some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 16) {
                ArtworkTile(
                    title: album.title,
                    subtitle: album.artist,
                    artworkURL: album.artworkPath.map { store.rootURL.appendingPathComponent($0) }
                )
                CompletionBar(rate: album.completionRate, label: "アートワーク完成度")
                playbackRow(for: album)
                FlowLayout(items: album.issues.map(\.label)) { item in
                    IssueBadge(text: item)
                }
                actionRow(for: album)
            }
        }
    }

    private func trackList(_ album: AlbumSummary) -> some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 12) {
                Text("曲")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppPalette.textPrimary)

                ForEach(album.tracks, id: \.id) { track in
                    trackRow(track, isLast: track.id == album.tracks.last?.id)
                }
            }
        }
    }

    private func trackRow(_ track: MusicTrack, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    selectedTrack = track
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(track.tags.title)
                                .font(.headline)
                                .foregroundStyle(AppPalette.textPrimary)
                            Text("Disc \(track.tags.discNumber ?? 1) • Track \(track.tags.trackNumber ?? 0)")
                                .font(.caption)
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        Spacer()
                        if track.relativeArtworkPath != nil {
                            Image(systemName: "photo.fill")
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        if playback.isCurrent(trackID: track.id) {
                            Image(systemName: playback.isPlaying ? "speaker.wave.2.fill" : "pause.circle.fill")
                                .foregroundStyle(AppPalette.textPrimary)
                        }
                        Image(systemName: "chevron.right")
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)

                Button {
                    play(track)
                } label: {
                    Image(systemName: playback.isCurrent(trackID: track.id) && playback.isPlaying ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 38, height: 38)
                        .background(AppPalette.muted, in: Circle())
                        .foregroundStyle(AppPalette.textPrimary)
                }
                .buttonStyle(.plain)
            }

            if !isLast {
                Divider()
            }
        }
    }

    @ViewBuilder
    private func actionRow(for album: AlbumSummary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(album.missingArtworkCount == 0 ? "このアルバムは完成しています。" : "あと \(album.missingArtworkCount) 曲で完成。")
                .font(.subheadline)
                .foregroundStyle(AppPalette.textPrimary)
            if album.missingArtworkCount > 0 {
                Text("右上の画像ボタンから、写真・Files・クリップボードでまとめて整えられます。")
                    .font(.caption)
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
    }

    private func playbackRow(for album: AlbumSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    toggleAlbumPlayback(album)
                } label: {
                    Label(
                        playback.isQueued(albumID: album.id) && playback.isPlaying ? "一時停止" : "再生",
                        systemImage: playback.isQueued(albumID: album.id) && playback.isPlaying ? "pause.fill" : "play.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(AppPalette.accent, in: Capsule())
                    .foregroundStyle(AppPalette.onAccent)
                }
                .buttonStyle(.plain)

                Button {
                    if let firstTrack = album.tracks.first {
                        playback.play(album: album, startingAt: firstTrack, libraryRoot: store.rootURL)
                    }
                } label: {
                        Label("先頭から", systemImage: "backward.end.fill")
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(AppPalette.muted, in: Capsule())
                            .foregroundStyle(AppPalette.textPrimary)
                }
                .buttonStyle(.plain)
            }

            if playback.isQueued(albumID: album.id), let currentItem = playback.currentItem {
                HStack {
                    Text("再生中: \(currentItem.title)")
                    Spacer()
                    Text("ループ: \(playback.repeatMode.shortLabel)")
                }
                .font(.caption)
                .foregroundStyle(AppPalette.textSecondary)
            }
        }
    }

    private func applyArtworkToAlbum(_ data: Data) async {
        guard let album else { return }
        await store.applyArtworkToAlbum(data, albumID: album.id)
    }

    private func toggleAlbumPlayback(_ album: AlbumSummary) {
        guard let firstTrack = album.tracks.first else { return }
        if playback.isQueued(albumID: album.id) {
            playback.togglePlayback()
        } else {
            playback.play(album: album, startingAt: firstTrack, libraryRoot: store.rootURL)
        }
    }

    private func play(_ track: MusicTrack) {
        guard let album else { return }
        if playback.isCurrent(trackID: track.id) {
            playback.togglePlayback()
        } else {
            playback.play(album: album, startingAt: track, libraryRoot: store.rootURL)
        }
    }
}
