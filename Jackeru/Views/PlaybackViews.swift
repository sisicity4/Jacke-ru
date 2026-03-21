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
                            .fill(Color.white.opacity(0.16))
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.9))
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
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(item.artist)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.62))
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
                                .background(Color.white.opacity(0.1), in: Circle())
                                .foregroundStyle(.white)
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
        } else {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .frame(width: 46, height: 46)
                .overlay {
                    Image(systemName: "opticaldisc.fill")
                        .foregroundStyle(.white.opacity(0.72))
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
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if let albumID = playback.currentItem?.albumID {
                        Button("アルバムを開く") {
                            dismiss()
                            openAlbum(albumID)
                        }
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
                .font(.system(.largeTitle, design: .serif, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(item.artist)
                .font(.title3.weight(.medium))
                .foregroundStyle(.white.opacity(0.72))
            Text(item.albumTitle)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.55))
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
            .tint(.white)

            HStack {
                Text(playback.currentTime.clockString)
                Spacer()
                Text(playback.duration.clockString)
            }
            .font(.caption)
            .foregroundStyle(.white.opacity(0.62))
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
                actionButton("アルバムを開く", systemImage: "square.grid.2x2") {
                    dismiss()
                    openAlbum(albumID)
                }
            }

            if let trackID = playback.currentItem?.id {
                actionButton("タグを編集", systemImage: "square.and.pencil") {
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
                    .font(.system(.title3, design: .serif, weight: .semibold))
                    .foregroundStyle(.white)

                ForEach(playback.queue) { item in
                    Button {
                        playback.playQueueItem(id: item.id)
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(playback.isCurrent(trackID: item.id) ? Color.white : Color.white.opacity(0.18))
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(item.artist)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.58))
                                    .lineLimit(1)
                            }
                            Spacer()
                            if playback.isCurrent(trackID: item.id) {
                                Image(systemName: playback.isPlaying ? "speaker.wave.2.fill" : "pause.circle.fill")
                                    .foregroundStyle(.white.opacity(0.78))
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
                .background(prominent ? Color.white : Color.white.opacity(0.08), in: Circle())
                .foregroundStyle(prominent ? .black : .white)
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
                .background(Color.white.opacity(0.08), in: Capsule())
                .foregroundStyle(.white)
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
        } else {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .frame(height: 320)
                .overlay {
                    Image(systemName: "opticaldisc.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(.white.opacity(0.72))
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
