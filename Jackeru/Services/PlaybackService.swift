import AVFAudio
import Foundation

enum PlaybackRepeatMode: String, CaseIterable, Sendable {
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
    private var audioPlayer: AVAudioPlayer?
    private var progressTimer: Timer?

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

    init() {
        delegateProxy.didFinishPlayback = { [weak self] in
            Task { @MainActor in
                self?.handleTrackCompletion()
            }
        }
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

    private func startPlayback(at index: Int) {
        guard queue.indices.contains(index) else { return }

        do {
            try prepareAudioSession()
            let player = try AVAudioPlayer(contentsOf: queue[index].audioURL)
            player.delegate = delegateProxy
            player.prepareToPlay()
            audioPlayer = player
            currentIndex = index
            duration = player.duration
            currentTime = player.currentTime
            player.play()
            isPlaying = player.isPlaying
            startTimer()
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
        guard let audioPlayer else { return }
        currentTime = audioPlayer.currentTime
        duration = audioPlayer.duration
        isPlaying = audioPlayer.isPlaying
    }
}

private final class AudioPlayerDelegateProxy: NSObject, AVAudioPlayerDelegate {
    var didFinishPlayback: (() -> Void)?

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        didFinishPlayback?()
    }
}
