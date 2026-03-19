import PhotosUI
import SwiftUI

struct AlbumDetailView: View {
    @EnvironmentObject private var store: LibraryStore
    let albumID: String

    @State private var selectedTrack: MusicTrack?
    @State private var photoItem: PhotosPickerItem?
    @State private var isImageImporterPresented = false

    private var album: AlbumSummary? {
        store.album(id: albumID)
    }

    var body: some View {
        content
            .navigationTitle(album?.title ?? "Album")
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
                    albumMenu
                }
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
            Text("Album not found")
                .foregroundStyle(.white)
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
                CompletionBar(rate: album.completionRate, label: "Artwork coverage")
                FlowLayout(items: album.issues.map(\.rawValue)) { item in
                    IssueBadge(text: item)
                }
                actionRow(for: album)
            }
        }
    }

    private func trackList(_ album: AlbumSummary) -> some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 12) {
                Text("Tracks")
                    .font(.system(.title3, design: .serif, weight: .semibold))
                    .foregroundStyle(.white)

                ForEach(album.tracks, id: \.id) { track in
                    trackRow(track, isLast: track.id == album.tracks.last?.id)
                }
            }
        }
    }

    private func trackRow(_ track: MusicTrack, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            Button {
                selectedTrack = track
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(track.tags.title)
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("Disc \(track.tags.discNumber ?? 1) • Track \(track.tags.trackNumber ?? 0)")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    Spacer()
                    if track.relativeArtworkPath != nil {
                        Image(systemName: "photo.fill")
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.white.opacity(0.4))
                }
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)

            if !isLast {
                Divider().background(Color.white.opacity(0.08))
            }
        }
    }

    @ViewBuilder
    private func actionRow(for album: AlbumSummary) -> some View {
        HStack {
            Text(album.missingArtworkCount == 0 ? "このアルバムは完成しています。" : "あと \(album.missingArtworkCount) 曲で完成。")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.74))
            Spacer()
        }
    }

    private func applyArtworkToAlbum(_ data: Data) async {
        guard let album else { return }
        await store.applyArtworkToAlbum(data, albumID: album.id)
    }
}
