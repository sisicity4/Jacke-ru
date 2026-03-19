import PhotosUI
import SwiftUI

struct TrackEditorView: View {
    @EnvironmentObject private var store: LibraryStore
    @Environment(\.dismiss) private var dismiss

    let trackID: UUID

    @State private var draft = TrackEditorDraft(tags: .empty, artworkData: nil, applyArtworkToAlbum: true)
    @State private var photoItem: PhotosPickerItem?
    @State private var isImageImporterPresented = false

    private var track: MusicTrack? {
        store.track(id: trackID)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let track {
                    Section("Artwork") {
                        artworkPreview(for: track)
                        Toggle("同じアルバムにも適用", isOn: $draft.applyArtworkToAlbum)

                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label("写真から選ぶ", systemImage: "photo")
                        }
                        Button {
                            isImageImporterPresented = true
                        } label: {
                            Label("Files から選ぶ", systemImage: "folder")
                        }
                        Button {
                            do {
                                draft.artworkData = try store.imageFromClipboardData()
                            } catch {
                                store.lastError = error.localizedDescription
                            }
                        } label: {
                            Label("クリップボードから使う", systemImage: "doc.on.clipboard")
                        }
                    }

                    Section("Tags") {
                        TextField("曲名", text: $draft.tags.title)
                        TextField("アーティスト", text: $draft.tags.artist)
                        TextField("アルバム名", text: $draft.tags.albumTitle)
                        TextField("Album Artist", text: $draft.tags.albumArtist)
                        TextField("Genre", text: $draft.tags.genre)
                        TextField("Track", value: $draft.tags.trackNumber, format: .number)
                            .keyboardType(.numberPad)
                        TextField("Disc", value: $draft.tags.discNumber, format: .number)
                            .keyboardType(.numberPad)
                        TextField("Year", value: $draft.tags.year, format: .number)
                            .keyboardType(.numberPad)
                        TextField("Comment", text: $draft.tags.comment, axis: .vertical)
                            .lineLimit(3...6)
                    }

                    if store.hasBackup(for: track) {
                        Section("Safety") {
                            Button("最新バックアップを復元", role: .destructive) {
                                Task {
                                    let didRestore = await store.restoreLatestBackup(for: trackID)
                                    if didRestore {
                                        dismiss()
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(StudioBackground())
            .navigationTitle("Edit Track")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        Task {
                            let didSave = await store.saveEdits(trackID: trackID, draft: draft)
                            if didSave {
                                dismiss()
                            }
                        }
                    }
                    .fontWeight(.semibold)
                }
            }
            .task {
                if let track {
                    draft = TrackEditorDraft(tags: track.tags, artworkData: nil, applyArtworkToAlbum: true)
                }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    draft.artworkData = try? await item.loadTransferable(type: Data.self)
                }
            }
            .fileImporter(isPresented: $isImageImporterPresented, allowedContentTypes: [.image]) { result in
                switch result {
                case let .success(url):
                    let accessing = url.startAccessingSecurityScopedResource()
                    defer {
                        if accessing {
                            url.stopAccessingSecurityScopedResource()
                        }
                    }
                    draft.artworkData = try? Data(contentsOf: url)
                case let .failure(error):
                    store.lastError = error.localizedDescription
                }
            }
        }
    }

    @ViewBuilder
    private func artworkPreview(for track: MusicTrack) -> some View {
        if let data = draft.artworkData, let uiImage = UIImage(data: data) {
            VStack(alignment: .leading, spacing: 10) {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(1, contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                Text("新しいアートワークを保存前にプレビュー中")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
            }
            .listRowBackground(Color.clear)
            .padding(.vertical, 4)
        } else {
            ArtworkTile(
                title: draft.tags.title.isEmpty ? track.tags.title : draft.tags.title,
                subtitle: draft.tags.artist.isEmpty ? track.tags.artist : draft.tags.artist,
                artworkURL: track.relativeArtworkPath.map { store.rootURL.appendingPathComponent($0) }
            )
        }
    }
}
