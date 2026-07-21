import PhotosUI
import SwiftUI

struct TrackEditorView: View {
    @EnvironmentObject private var store: LibraryStore
    @EnvironmentObject private var playback: PlaybackStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var shazam = ShazamRecognitionStore()

    let trackID: UUID

    @State private var draft = TrackEditorDraft(tags: .empty, artworkData: nil, applyArtworkToAlbum: true)
    @State private var photoItem: PhotosPickerItem?
    @State private var isImageImporterPresented = false
    @State private var selectedBackup: TrackBackupEntry?

    private var track: MusicTrack? {
        store.track(id: trackID)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let track {
                    Section("試聴") {
                        previewControls(for: track)
                    }

                    Section("アートワーク") {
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

                    Section("タグ") {
                        shazamSection(for: track)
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
                        Section("バックアップ") {
                            Button("最新バックアップを復元", role: .destructive) {
                                Task {
                                    let didRestore = await store.restoreLatestBackup(for: trackID)
                                    if didRestore {
                                        dismiss()
                                    }
                                }
                            }

                            ForEach(store.backups(for: track)) { backup in
                                Button {
                                    selectedBackup = backup
                                } label: {
                                    HStack {
                                        Text(backup.label)
                                        Spacer()
                                        Text("この時点へ戻す")
                                            .font(.caption)
                                            .foregroundStyle(AppPalette.textSecondary)
                                    }
                                }
                                .foregroundStyle(AppPalette.textPrimary)
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(StudioBackground())
            .navigationTitle("曲を編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("閉じる") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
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
            .alert(
                "バックアップを復元",
                isPresented: Binding(
                    get: { selectedBackup != nil },
                    set: { isPresented in
                        if !isPresented {
                            selectedBackup = nil
                        }
                    }
                ),
                actions: {
                    if let backup = selectedBackup {
                        Button("\(backup.label) に戻す", role: .destructive) {
                            Task {
                                let didRestore = await store.restoreBackup(for: trackID, backupURL: backup.url)
                                selectedBackup = nil
                                if didRestore {
                                    dismiss()
                                }
                            }
                        }
                    }
                    Button("キャンセル", role: .cancel) {
                        selectedBackup = nil
                    }
                },
                message: {
                    Text("この時点の音声タグとアートワークへ戻します。")
                }
            )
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
                    .foregroundStyle(AppPalette.textSecondary)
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

    @ViewBuilder
    private func previewControls(for track: MusicTrack) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Button {
                    if playback.isCurrent(trackID: track.id) {
                        playback.togglePlayback()
                    } else {
                        playback.play(track: track, libraryRoot: store.rootURL)
                    }
                } label: {
                    Label(
                        playback.isCurrent(trackID: track.id) && playback.isPlaying ? "一時停止" : "試聴する",
                        systemImage: playback.isCurrent(trackID: track.id) && playback.isPlaying ? "pause.fill" : "play.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(AppPalette.accent, in: Capsule())
                    .foregroundStyle(AppPalette.onAccent)
                }
                .buttonStyle(.plain)
            }

            Slider(
                value: Binding(
                    get: { playback.isCurrent(trackID: track.id) ? playback.currentTime : 0 },
                    set: { playback.seek(to: $0) }
                ),
                in: 0...max(playback.isCurrent(trackID: track.id) ? playback.duration : 1, 1)
            )
            .tint(AppPalette.textPrimary)
            .disabled(!playback.isCurrent(trackID: track.id))

            HStack {
                Text(playback.isCurrent(trackID: track.id) ? playback.currentTime.clockString : "0:00")
                Spacer()
                Text(playback.isCurrent(trackID: track.id) ? playback.duration.clockString : "0:00")
            }
            .font(.caption)
            .foregroundStyle(AppPalette.textSecondary)

            Text(playback.isCurrent(trackID: track.id) ? previewCaption(for: track) : "試聴を始めると、この場で再生位置を確認できます。")
                .font(.caption)
                .foregroundStyle(AppPalette.textSecondary)
        }
        .listRowBackground(Color.clear)
        .padding(.vertical, 4)
    }

    private func previewCaption(for track: MusicTrack) -> String {
        guard playback.isCurrent(trackID: track.id) else {
            return "試聴を始めると、この場で再生位置を確認できます。"
        }
        if playback.repeatMode == .one {
            return "編集しながら頭出しで確認できます。1曲ループ中です。"
        }
        if playback.repeatMode == .all {
            return "編集しながら頭出しで確認できます。アルバムループ中です。"
        }
        return "編集しながら頭出しで確認できます。"
    }

    @ViewBuilder
    private func shazamSection(for track: MusicTrack) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                Task {
                    shazam.clear()
                    await shazam.recognize(audioURL: store.rootURL.appendingPathComponent(track.relativeAudioPath))
                }
            } label: {
                Label(shazam.isRecognizing ? "認識中..." : "ShazamKit で候補を探す", systemImage: "waveform.badge.magnifyingglass")
            }
            .disabled(shazam.isRecognizing)

            if let suggestion = shazam.suggestion {
                VStack(alignment: .leading, spacing: 6) {
                    Text("候補: \(suggestion.title)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("\(suggestion.artist) • \(suggestion.albumTitle)")
                        .font(.caption)
                        .foregroundStyle(AppPalette.textSecondary)
                    Button("候補を反映") {
                        if !suggestion.title.isEmpty {
                            draft.tags.title = suggestion.title
                        }
                        if !suggestion.artist.isEmpty {
                            draft.tags.artist = suggestion.artist
                        }
                        if !suggestion.albumTitle.isEmpty {
                            draft.tags.albumTitle = suggestion.albumTitle
                        }
                    }
                    .font(.caption.weight(.semibold))
                }
            } else if let error = shazam.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
    }
}
