import SwiftUI

struct MiniPlayerBar: View {
    @EnvironmentObject private var playback: PlaybackStore

    let openNowPlaying: () -> Void

    var body: some View {
        if let item = playback.currentItem {
            GlassPanel {
                VStack(spacing: 10) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(AppPalette.muted)
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(AppPalette.accent)
                                    .frame(width: max(20, proxy.size.width * progress))
                            }
                    }
                    .frame(height: 4)

                    HStack(spacing: 14) {
                        artwork(item.artworkURL)

                        Button(action: openNowPlaying) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                    .lineLimit(1)
                                Text(item.artist)
                                    .font(.caption)
                                    .foregroundStyle(AppPalette.textSecondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)

                        Button {
                            playback.togglePlayback()
                        } label: {
                            Image(systemName: playback.isPlaying ? "pause.fill" : "play.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(width: 38, height: 38)
                                .background(AppPalette.controlBackground, in: Circle())
                                .overlay(Circle().stroke(AppPalette.border, lineWidth: 1))
                                .foregroundStyle(AppPalette.textPrimary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 6)
        }
    }

    private var progress: CGFloat {
        guard playback.duration > 0 else { return 0 }
        return CGFloat(playback.currentTime / playback.duration)
    }

    @ViewBuilder
    private func artwork(_ url: URL?) -> some View {
        if let url, let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(1, contentMode: .fill)
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(AppPalette.border, lineWidth: 1)
                }
        } else {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppPalette.controlBackground)
                .frame(width: 46, height: 46)
                .overlay {
                    Image(systemName: "opticaldisc")
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(AppPalette.border, lineWidth: 1)
                }
        }
    }
}

struct NowPlayingSheet: View {
    @EnvironmentObject private var playback: PlaybackStore
    @Environment(\.dismiss) private var dismiss

    let openAlbum: (String) -> Void
    let editTrack: (UUID) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                StudioBackground()

                ScrollView {
                    VStack(spacing: 24) {
                        if let item = playback.currentItem {
                            artwork(item.artworkURL)
                            titleBlock(item)
                            progressSection
                            controls
                            actions
                            queueSection
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                    .padding(.bottom, 40)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("閉じる") {
                        dismiss()
                    }
                    .foregroundStyle(AppPalette.textPrimary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if let albumID = playback.currentItem?.albumID {
                        Button("アルバム") {
                            dismiss()
                            openAlbum(albumID)
                        }
                        .foregroundStyle(AppPalette.textPrimary)
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func titleBlock(_ item: PlaybackItem) -> some View {
        VStack(spacing: 8) {
            Text(item.title)
                .font(.system(.largeTitle, design: .default, weight: .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .multilineTextAlignment(.center)
            Text(item.artist)
                .font(.title3.weight(.medium))
                .foregroundStyle(AppPalette.textPrimary)
            Text(item.albumTitle)
                .font(.subheadline)
                .foregroundStyle(AppPalette.textSecondary)
        }
    }

    private var progressSection: some View {
        VStack(spacing: 10) {
            Slider(
                value: Binding(
                    get: { playback.currentTime },
                    set: { playback.seek(to: $0) }
                ),
                in: 0...max(playback.duration, 1)
            )
            .tint(AppPalette.textPrimary)

            HStack {
                Text(playback.currentTime.clockString)
                Spacer()
                Text(playback.duration.clockString)
            }
            .font(.caption)
            .foregroundStyle(AppPalette.textSecondary)
        }
    }

    private var controls: some View {
        HStack(spacing: 18) {
            controlButton("backward.fill") {
                playback.playPreviousOrRestart()
            }
            controlButton(playback.isPlaying ? "pause.fill" : "play.fill", prominent: true) {
                playback.togglePlayback()
            }
            controlButton("forward.fill") {
                playback.playNext()
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 12) {
            actionButton(playback.repeatMode.label, systemImage: playback.repeatMode.iconName) {
                playback.cycleRepeatMode()
            }

            HStack(spacing: 10) {
                if let albumID = playback.currentItem?.albumID {
                    actionButton("アルバム", systemImage: "square.grid.2x2") {
                        dismiss()
                        openAlbum(albumID)
                    }
                }

                if let trackID = playback.currentItem?.id {
                    actionButton("編集", systemImage: "square.and.pencil") {
                        dismiss()
                        editTrack(trackID)
                    }
                }
            }
        }
    }

    private var queueSection: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 12) {
                Text("Queue")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppPalette.textPrimary)

                ForEach(playback.queue) { item in
                    Button {
                        playback.playQueueItem(id: item.id)
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(playback.isCurrent(trackID: item.id) ? AppPalette.accent : AppPalette.muted)
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                    .lineLimit(1)
                                Text(item.artist)
                                    .font(.caption)
                                    .foregroundStyle(AppPalette.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if playback.isCurrent(trackID: item.id) {
                                Image(systemName: playback.isPlaying ? "speaker.wave.2.fill" : "pause.circle.fill")
                                    .foregroundStyle(AppPalette.textPrimary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func controlButton(_ systemName: String, prominent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(prominent ? .title2 : .title3)
                .frame(width: prominent ? 60 : 44, height: prominent ? 60 : 44)
                .background(prominent ? AppPalette.accent : AppPalette.controlBackground, in: Circle())
                .overlay(Circle().stroke(prominent ? Color.clear : AppPalette.border, lineWidth: 1))
                .foregroundStyle(prominent ? AppPalette.onAccent : AppPalette.textPrimary)
        }
        .buttonStyle(.plain)
    }

    private func actionButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(AppPalette.muted, in: Capsule())
                .foregroundStyle(AppPalette.textPrimary)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func artwork(_ url: URL?) -> some View {
        if let url, let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(1, contentMode: .fill)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .stroke(AppPalette.border, lineWidth: 1)
                }
        } else {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(AppPalette.controlBackground)
                .frame(height: 320)
                .overlay {
                    Image(systemName: "opticaldisc")
                        .font(.system(size: 56))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .stroke(AppPalette.border, lineWidth: 1)
                }
        }
    }
}

extension TimeInterval {
    var clockString: String {
        guard isFinite else { return "0:00" }
        let totalSeconds = max(Int(self.rounded()), 0)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return "\(minutes):" + String(format: "%02d", seconds)
    }
}
