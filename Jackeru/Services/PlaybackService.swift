import AVFAudio
import Foundation
import MediaPlayer
import UIKit

enum PlaybackRepeatMode: String, CaseIterable, Sendable, Codable {
    case off
    case all
    case one

    var iconName: String {
        switch self {
        case .off:
            return "repeat"
        case .all:
            return "repeat"
        case .one:
            return "repeat.1"
        }
    }

    var label: String {
        switch self {
        case .off:
            return "ループオフ"
        case .all:
            return "アルバムループ"
        case .one:
            return "1曲ループ"
        }
    }

    var shortLabel: String {
        switch self {
        case .off:
            return "オフ"
        case .all:
            return "アルバム"
        case .one:
            return "1曲"
        }
    }

    func next() -> PlaybackRepeatMode {
        switch self {
        case .off:
            return .all
        case .all:
            return .one
        case .one:
            return .off
        }
    }
}

struct PlaybackItem: Identifiable, Equatable, Sendable {
    let id: UUID
    let albumID: String
    let title: String
    let artist: String
    let albumTitle: String
    let audioURL: URL
    let artworkURL: URL?

    init(track: MusicTrack, libraryRoot: URL) {
        id = track.id
        albumID = track.albumGroupingKey
        title = track.tags.title.nonEmpty ?? track.fileStem
        artist = track.tags.artist.nonEmpty ?? track.tags.albumArtist.nonEmpty ?? "Unknown Artist"
        albumTitle = track.tags.albumTitle.nonEmpty ?? track.fileStem
        audioURL = libraryRoot.appendingPathComponent(track.relativeAudioPath)
        artworkURL = track.relativeArtworkPath.map { libraryRoot.appendingPathComponent($0) }
    }
}

private struct PlaybackSnapshot: Codable {
    var queue: [PlaybackItemSnapshot]
    var currentIndex: Int?
    var currentTime: TimeInterval
    var repeatMode: PlaybackRepeatMode
}

private struct PlaybackItemSnapshot: Codable {
    let id: UUID
    let albumID: String
    let title: String
    let artist: String
    let albumTitle: String
    let audioURL: URL
    let artworkURL: URL?
}

private extension PlaybackItem {
    init(snapshot: PlaybackItemSnapshot) {
        id = snapshot.id
        albumID = snapshot.albumID
        title = snapshot.title
        artist = snapshot.artist
        albumTitle = snapshot.albumTitle
        audioURL = snapshot.audioURL
        artworkURL = snapshot.artworkURL
    }

    var snapshot: PlaybackItemSnapshot {
        PlaybackItemSnapshot(
            id: id,
            albumID: albumID,
            title: title,
            artist: artist,
            albumTitle: albumTitle,
            audioURL: audioURL,
            artworkURL: artworkURL
        )
    }
}

@MainActor
final class PlaybackStore: ObservableObject {
    @Published private(set) var queue: [PlaybackItem] = []
    @Published private(set) var currentIndex: Int?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var repeatMode: PlaybackRepeatMode = .off
    @Published var isPresentingNowPlaying = false
    @Published var lastError: String?

    private let delegateProxy = AudioPlayerDelegateProxy()
    private let defaults: UserDefaults
    private let snapshotKey = "playback.snapshot"
    private var audioPlayer: AVAudioPlayer?
    private var progressTimer: Timer?
    private var pendingStartTime: TimeInterval?

    var currentItem: PlaybackItem? {
        guard let currentIndex, queue.indices.contains(currentIndex) else { return nil }
        return queue[currentIndex]
    }

    var hasNext: Bool {
        guard let currentIndex else { return false }
        return queue.index(after: currentIndex) < queue.endIndex
    }

    var hasPrevious: Bool {
        guard let currentIndex else { return false }
        return currentIndex > queue.startIndex
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        delegateProxy.didFinishPlayback = { [weak self] in
            Task { @MainActor in
                self?.handleTrackCompletion()
            }
        }
        configureRemoteCommands()
        restoreSnapshot()
        updateNowPlayingInfo()
    }

    func play(album: AlbumSummary, startingAt track: MusicTrack, libraryRoot: URL) {
        let items = album.tracks.map { PlaybackItem(track: $0, libraryRoot: libraryRoot) }
        guard let startingIndex = album.tracks.firstIndex(where: { $0.id == track.id }) else { return }
        play(items: items, startingIndex: startingIndex)
    }

    func play(track: MusicTrack, libraryRoot: URL) {
        play(items: [PlaybackItem(track: track, libraryRoot: libraryRoot)], startingIndex: 0)
    }

    func togglePlayback() {
        if audioPlayer == nil, let currentIndex, queue.indices.contains(currentIndex) {
            startPlayback(at: currentIndex, startTime: currentTime)
            return
        }
        guard let audioPlayer else { return }
        if audioPlayer.isPlaying {
            audioPlayer.pause()
            isPlaying = false
            stopTimer()
        } else {
            audioPlayer.play()
            isPlaying = true
            startTimer()
        }
        syncProgress()
        persistSnapshot()
    }

    func playNext() {
        guard let currentIndex else { return }
        let nextIndex = queue.index(after: currentIndex)
        guard queue.indices.contains(nextIndex) else {
            if repeatMode == .all, !queue.isEmpty {
                startPlayback(at: queue.startIndex)
                return
            }
            finishQueue(keepCurrentItem: true)
            return
        }
        startPlayback(at: nextIndex)
    }

    func playPreviousOrRestart() {
        guard let currentIndex else { return }
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        let previousIndex = queue.index(before: currentIndex)
        guard queue.indices.contains(previousIndex) else {
            if repeatMode == .all, let lastIndex = queue.indices.last {
                startPlayback(at: lastIndex)
                return
            }
            seek(to: 0)
            return
        }
        startPlayback(at: previousIndex)
    }

    func seek(to time: TimeInterval) {
        guard let audioPlayer else { return }
        audioPlayer.currentTime = min(max(0, time), audioPlayer.duration)
        syncProgress()
        persistSnapshot()
    }

    func skip(by delta: TimeInterval) {
        seek(to: currentTime + delta)
    }

    func playQueueItem(id: UUID) {
        guard let targetIndex = queue.firstIndex(where: { $0.id == id }) else { return }
        startPlayback(at: targetIndex)
    }

    func cycleRepeatMode() {
        repeatMode = repeatMode.next()
        updateNowPlayingInfo()
        persistSnapshot()
    }

    func presentNowPlaying() {
        guard currentItem != nil else { return }
        isPresentingNowPlaying = true
    }

    func dismissNowPlaying() {
        isPresentingNowPlaying = false
    }

    func isCurrent(trackID: UUID) -> Bool {
        currentItem?.id == trackID
    }

    func isPlaying(albumID: String) -> Bool {
        isPlaying && currentItem?.albumID == albumID
    }

    func isQueued(albumID: String) -> Bool {
        currentItem?.albumID == albumID
    }

    func clearError() {
        lastError = nil
    }

    private func play(items: [PlaybackItem], startingIndex: Int) {
        guard items.indices.contains(startingIndex) else { return }

        if queue.map(\.id) == items.map(\.id), currentIndex == startingIndex {
            if isPlaying {
                presentNowPlaying()
            } else {
                togglePlayback()
            }
            return
        }

        queue = items
        startPlayback(at: startingIndex)
    }

    private func startPlayback(at index: Int, startTime: TimeInterval? = nil) {
        guard queue.indices.contains(index) else { return }

        do {
            try prepareAudioSession()
            let player = try AVAudioPlayer(contentsOf: queue[index].audioURL)
            player.delegate = delegateProxy
            player.prepareToPlay()
            audioPlayer = player
            currentIndex = index
            if let startTime {
                player.currentTime = min(max(0, startTime), player.duration)
            } else if let pendingStartTime {
                player.currentTime = min(max(0, pendingStartTime), player.duration)
                self.pendingStartTime = nil
            }
            duration = player.duration
            currentTime = player.currentTime
            player.play()
            isPlaying = player.isPlaying
            startTimer()
            updateNowPlayingInfo()
            persistSnapshot()
        } catch {
            lastError = "再生を開始できませんでした。\(error.localizedDescription)"
            finishQueue()
        }
    }

    private func handleTrackCompletion() {
        if repeatMode == .one, let currentIndex {
            startPlayback(at: currentIndex)
        } else if hasNext {
            playNext()
        } else if repeatMode == .all, !queue.isEmpty {
            startPlayback(at: queue.startIndex)
        } else {
            finishQueue(keepCurrentItem: true)
        }
    }

    private func finishQueue(keepCurrentItem: Bool = false) {
        audioPlayer?.stop()
        audioPlayer = nil
        isPlaying = false
        stopTimer()
        if keepCurrentItem {
            currentTime = duration
        } else {
            queue = []
            currentIndex = nil
            currentTime = 0
            duration = 0
        }
        updateNowPlayingInfo()
        persistSnapshot()
    }

    private func prepareAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [])
        try session.setActive(true)
    }

    private func startTimer() {
        stopTimer()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.syncProgress()
            }
        }
    }

    private func stopTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func syncProgress() {
        if let audioPlayer {
            currentTime = audioPlayer.currentTime
            duration = audioPlayer.duration
            isPlaying = audioPlayer.isPlaying
        }
        updateNowPlayingInfo()
        persistSnapshot()
    }

    private func configureRemoteCommands() {
        let commandCenter = MPRemoteCommandCenter.shared()
        commandCenter.playCommand.isEnabled = true
        commandCenter.pauseCommand.isEnabled = true
        commandCenter.nextTrackCommand.isEnabled = true
        commandCenter.previousTrackCommand.isEnabled = true
        commandCenter.changePlaybackPositionCommand.isEnabled = true

        commandCenter.playCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if !self.isPlaying {
                self.togglePlayback()
            }
            return .success
        }
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if self.isPlaying {
                self.togglePlayback()
            }
            return .success
        }
        commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            self?.playNext()
            return .success
        }
        commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            self?.playPreviousOrRestart()
            return .success
        }
        commandCenter.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self, let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            self.seek(to: event.positionTime)
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard let currentItem else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }

        var nowPlaying: [String: Any] = [
            MPMediaItemPropertyTitle: currentItem.title,
            MPMediaItemPropertyArtist: currentItem.artist,
            MPMediaItemPropertyAlbumTitle: currentItem.albumTitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]

        if let artworkURL = currentItem.artworkURL,
           let image = UIImage(contentsOfFile: artworkURL.path) {
            nowPlaying[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlaying
    }

    private func persistSnapshot() {
        let snapshot = PlaybackSnapshot(
            queue: queue.map(\.snapshot),
            currentIndex: currentIndex,
            currentTime: currentTime,
            repeatMode: repeatMode
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: snapshotKey)
        }
    }

    private func restoreSnapshot() {
        guard let data = defaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(PlaybackSnapshot.self, from: data)
        else {
            return
        }

        queue = snapshot.queue.map(PlaybackItem.init(snapshot:))
        currentIndex = snapshot.currentIndex
        currentTime = snapshot.currentTime
        repeatMode = snapshot.repeatMode
        pendingStartTime = snapshot.currentTime
        if let currentIndex, queue.indices.contains(currentIndex),
           let attributes = try? FileManager.default.attributesOfItem(atPath: queue[currentIndex].audioURL.path),
           let size = attributes[.size] as? NSNumber,
           size.intValue == 0 {
            currentTime = 0
        }
    }
}

private final class AudioPlayerDelegateProxy: NSObject, AVAudioPlayerDelegate {
    var didFinishPlayback: (() -> Void)?

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        didFinishPlayback?()
    }
}
