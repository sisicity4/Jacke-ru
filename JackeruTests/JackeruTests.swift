import Foundation
import XCTest
@testable import Jackeru

@MainActor
final class JackeruTests: XCTestCase {
    private var temporaryDirectories: [URL] = []

    override func tearDown() {
        let fileManager = FileManager.default
        for url in temporaryDirectories {
            try? fileManager.removeItem(at: url)
        }
        temporaryDirectories.removeAll()
        super.tearDown()
    }

    func testAlbumCompletionRateReflectsArtworkCoverage() {
        let first = MusicTrack(
            id: UUID(),
            originalFileName: "a.mp3",
            relativeAudioPath: "Audio/a.mp3",
            relativeArtworkPath: "Artwork/shared.jpg",
            format: .mp3,
            tags: TrackTagSnapshot(title: "A", artist: "Artist", albumTitle: "Album", albumArtist: "Artist", trackNumber: 1, discNumber: 1, year: 2024, genre: "", comment: ""),
            importedAt: .now,
            editedAt: .now
        )
        let second = MusicTrack(
            id: UUID(),
            originalFileName: "b.mp3",
            relativeAudioPath: "Audio/b.mp3",
            relativeArtworkPath: nil,
            format: .mp3,
            tags: TrackTagSnapshot(title: "B", artist: "Artist", albumTitle: "Album", albumArtist: "Artist", trackNumber: 2, discNumber: 1, year: 2024, genre: "", comment: ""),
            importedAt: .now,
            editedAt: .now
        )

        let album = AlbumSummary.make(for: [first, second])
        XCTAssertEqual(album.completionRate, 0.5, accuracy: 0.001)
        XCTAssertTrue(album.issues.contains(.mixedArtwork))
    }

    func testAlbumSummaryDoesNotFlagValidMultiDiscAlbumAsInconsistent() {
        let tracks = [
            makeTrack(title: "A1", track: 1, disc: 1),
            makeTrack(title: "A2", track: 2, disc: 1),
            makeTrack(title: "B1", track: 1, disc: 2),
            makeTrack(title: "B2", track: 2, disc: 2)
        ]

        let album = AlbumSummary.make(for: tracks)

        XCTAssertFalse(album.issues.contains(.inconsistentDiscNumbers))
    }

    func testAlbumSummaryDetectsTrackNumberGap() {
        let tracks = [
            makeTrack(title: "A1", track: 1, disc: 1),
            makeTrack(title: "A3", track: 3, disc: 1)
        ]

        let album = AlbumSummary.make(for: tracks)

        XCTAssertTrue(album.issues.contains(.trackNumberGap))
    }

    func testAlbumSummaryDetectsDuplicateTrackNumbers() {
        let tracks = [
            makeTrack(title: "A1", track: 1, disc: 1),
            makeTrack(title: "A1-alt", track: 1, disc: 1)
        ]

        let album = AlbumSummary.make(for: tracks)

        XCTAssertTrue(album.issues.contains(.duplicateTrackNumbers))
    }

    func testImportAudioRollsBackCreatedFilesWhenLaterWriteFails() async {
        let rootURL = makeTemporaryDirectory()
        let firstSource = makeSourceAudio(named: "first.mp3")
        let secondSource = makeSourceAudio(named: "second.mp3")
        let tagWriter = RecordingTagWriter()
        tagWriter.failOnWriteNumber = 2

        let store = LibraryStore(
            rootURL: rootURL,
            metadataReader: StubMetadataReader { _, _, fallbackTitle in
                ImportedMetadata(
                    tags: TrackTagSnapshot(
                        title: fallbackTitle,
                        artist: "Artist",
                        albumTitle: "Album",
                        albumArtist: "Artist",
                        trackNumber: 1,
                        discNumber: 1,
                        year: 2024,
                        genre: "Indie",
                        comment: ""
                    ),
                    artworkData: Data("artwork".utf8)
                )
            },
            tagWriter: tagWriter,
            artworkNormalizer: IdentityArtworkNormalizer()
        )

        let didImport = await store.importAudio(from: [firstSource, secondSource])

        XCTAssertFalse(didImport)
        XCTAssertTrue(store.tracks.isEmpty)
        XCTAssertTrue(contents(of: rootURL.appendingPathComponent("Audio")).isEmpty)
        XCTAssertTrue(contents(of: rootURL.appendingPathComponent("Artwork")).isEmpty)
    }

    func testSaveEditsKeepsTrackStateWhenWriterFails() async {
        let rootURL = makeTemporaryDirectory()
        let source = makeSourceAudio(named: "track.mp3")
        let tagWriter = RecordingTagWriter()

        let store = LibraryStore(
            rootURL: rootURL,
            metadataReader: StubMetadataReader { _, _, fallbackTitle in
                ImportedMetadata(
                    tags: TrackTagSnapshot(
                        title: fallbackTitle,
                        artist: "Artist",
                        albumTitle: "Album",
                        albumArtist: "Artist",
                        trackNumber: 1,
                        discNumber: 1,
                        year: 2024,
                        genre: "Indie",
                        comment: ""
                    ),
                    artworkData: nil
                )
            },
            tagWriter: tagWriter,
            artworkNormalizer: IdentityArtworkNormalizer()
        )

        let didImport = await store.importAudio(from: [source])
        XCTAssertTrue(didImport)
        guard let track = store.tracks.first else {
            XCTFail("Expected imported track")
            return
        }

        tagWriter.failNextWrite = true
        let draft = TrackEditorDraft(
            tags: TrackTagSnapshot(
                title: "Renamed",
                artist: "Artist",
                albumTitle: "Album",
                albumArtist: "Artist",
                trackNumber: 1,
                discNumber: 1,
                year: 2025,
                genre: "Dream Pop",
                comment: "updated"
            ),
            artworkData: nil,
            applyArtworkToAlbum: false
        )

        let didSave = await store.saveEdits(trackID: track.id, draft: draft)

        XCTAssertFalse(didSave)
        XCTAssertEqual(store.track(id: track.id)?.tags.title, track.tags.title)
        XCTAssertEqual(store.track(id: track.id)?.tags.year, track.tags.year)
    }

    func testDuplicateIssueDetectionUsesNearStringDistance() async {
        let rootURL = makeTemporaryDirectory()
        let firstSource = makeSourceAudio(named: "one.mp3")
        let secondSource = makeSourceAudio(named: "two.mp3")

        let store = LibraryStore(
            rootURL: rootURL,
            metadataReader: StubMetadataReader { _, _, fallbackTitle in
                let albumTitle = fallbackTitle == "one" ? "Bloom" : "Blooom"
                return ImportedMetadata(
                    tags: TrackTagSnapshot(
                        title: fallbackTitle,
                        artist: "Artist",
                        albumTitle: albumTitle,
                        albumArtist: "Artist",
                        trackNumber: 1,
                        discNumber: 1,
                        year: 2024,
                        genre: "",
                        comment: ""
                    ),
                    artworkData: nil
                )
            },
            tagWriter: RecordingTagWriter(),
            artworkNormalizer: IdentityArtworkNormalizer()
        )

        let didImport = await store.importAudio(from: [firstSource, secondSource])
        XCTAssertTrue(didImport)
        XCTAssertEqual(store.duplicateIssues.count, 1)
    }

    func testBackupServiceKeepsOnlyNewestBackups() throws {
        let rootURL = makeTemporaryDirectory()
        let backupDirectory = rootURL.appendingPathComponent("Backups", isDirectory: true)
        let audioDirectory = rootURL.appendingPathComponent("Audio", isDirectory: true)
        try FileManager.default.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: audioDirectory, withIntermediateDirectories: true)

        let track = MusicTrack(
            id: UUID(),
            originalFileName: "track.mp3",
            relativeAudioPath: "Audio/track.mp3",
            relativeArtworkPath: nil,
            format: .mp3,
            tags: .empty,
            importedAt: .now,
            editedAt: .now
        )
        let liveURL = rootURL.appendingPathComponent(track.relativeAudioPath)
        try Data("audio".utf8).write(to: liveURL, options: .atomic)

        let backupService = BackupService()
        for index in 0..<12 {
            try Data("audio-\(index)".utf8).write(to: liveURL, options: .atomic)
            try backupService.snapshot(for: track, libraryRoot: rootURL, backupDirectory: backupDirectory)
        }

        backupService.trimBackups(for: track, backupDirectory: backupDirectory, keeping: 10)

        let trackBackupDirectory = backupDirectory.appendingPathComponent(track.id.uuidString, isDirectory: true)
        let items = try FileManager.default.contentsOfDirectory(at: trackBackupDirectory, includingPropertiesForKeys: nil)
        XCTAssertEqual(items.count, 10)
    }

    func testAudioFormatSupportsFlacAndWaveExtensions() {
        XCTAssertEqual(AudioFormat(fileExtension: "flac"), .flac)
        XCTAssertEqual(AudioFormat(fileExtension: "wav"), .wav)
        XCTAssertEqual(AudioFormat(fileExtension: "wave"), .wav)
    }

    func testImportAudioAcceptsFlacAndWavWithStubServices() async {
        let rootURL = makeTemporaryDirectory()
        let flacSource = makeSourceAudio(named: "album.flac")
        let wavSource = makeSourceAudio(named: "take.wav")

        let store = LibraryStore(
            rootURL: rootURL,
            metadataReader: StubMetadataReader { _, format, fallbackTitle in
                ImportedMetadata(
                    tags: TrackTagSnapshot(
                        title: fallbackTitle,
                        artist: "Artist",
                        albumTitle: format == .flac ? "Lossless" : "Session",
                        albumArtist: "Artist",
                        trackNumber: 1,
                        discNumber: 1,
                        year: 2024,
                        genre: "Indie",
                        comment: ""
                    ),
                    artworkData: nil
                )
            },
            tagWriter: RecordingTagWriter(),
            artworkNormalizer: IdentityArtworkNormalizer()
        )

        let didImport = await store.importAudio(from: [flacSource, wavSource])

        XCTAssertTrue(didImport)
        XCTAssertEqual(store.tracks.count, 2)
        XCTAssertEqual(Set(store.tracks.map(\.format)), Set([.flac, .wav]))
    }

    func testPlaybackRepeatModeCyclesInExpectedOrder() {
        XCTAssertEqual(PlaybackRepeatMode.off.next(), .all)
        XCTAssertEqual(PlaybackRepeatMode.all.next(), .one)
        XCTAssertEqual(PlaybackRepeatMode.one.next(), .off)
    }

    func testCollectionTemplateBuildsRecentAndCompletedVariants() {
        let completeA = makeTrack(title: "A1", track: 1, disc: 1, albumTitle: "A", artworkPath: "Artwork/A.jpg")
        let completeB = makeTrack(title: "B1", track: 1, disc: 1, albumTitle: "B", artworkPath: "Artwork/B.jpg")
        let incomplete = makeTrack(title: "C1", track: 1, disc: 1, albumTitle: "C", artworkPath: nil)

        let templates = CollectionTemplate.build(from: AlbumSummary.build(from: [completeA, completeB, incomplete]))

        XCTAssertTrue(templates.contains(where: { $0.kind == .recentAdditions }))
        XCTAssertTrue(templates.contains(where: { $0.kind == .completedAlbums }))
        XCTAssertEqual(templates.first(where: { $0.kind == .completedAlbums })?.albums.count, 2)
    }

    func testManualTemplateStorePersistsSelectionsAndBuildsCuratedTemplates() {
        let suiteName = "ManualTemplateStoreTests-\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Expected isolated defaults suite")
            return
        }
        defaults.removePersistentDomain(forName: suiteName)

        let first = AlbumSummary.make(for: [makeTrack(title: "A1", track: 1, disc: 1, albumTitle: "Alpha")])
        let second = AlbumSummary.make(for: [makeTrack(title: "B1", track: 1, disc: 1, albumTitle: "Beta")])
        let store = ManualTemplateStore(defaults: defaults)

        store.setSelections([first.id, second.id], for: .curatedNine)
        let templates = store.templates(from: [first, second])

        XCTAssertEqual(store.selection(for: .curatedNine), [first.id, second.id])
        XCTAssertEqual(templates.first(where: { $0.kind == .curatedNine })?.albums.map(\.id), [first.id, second.id])

        let restored = ManualTemplateStore(defaults: defaults)
        XCTAssertEqual(restored.selection(for: .curatedNine), [first.id, second.id])
    }

    func testApplyBatchEditsUpdatesOnlyProvidedFields() async {
        let rootURL = makeTemporaryDirectory()
        let sourceA = makeSourceAudio(named: "batch-a.mp3")
        let sourceB = makeSourceAudio(named: "batch-b.mp3")
        let store = LibraryStore(
            rootURL: rootURL,
            metadataReader: StubMetadataReader { url, _, fallbackTitle in
                let trackNumber = url.lastPathComponent == "batch-a.mp3" ? 1 : 2
                return ImportedMetadata(
                    tags: TrackTagSnapshot(
                        title: fallbackTitle,
                        artist: "Artist",
                        albumTitle: "Batch Album",
                        albumArtist: "Original Album Artist",
                        trackNumber: trackNumber,
                        discNumber: 1,
                        year: 2021,
                        genre: "Original Genre",
                        comment: "Original Comment"
                    ),
                    artworkData: nil
                )
            },
            tagWriter: RecordingTagWriter(),
            artworkNormalizer: IdentityArtworkNormalizer()
        )

        let didImport = await store.importAudio(from: [sourceA, sourceB])
        XCTAssertTrue(didImport)
        guard let albumID = store.albumSummaries.first?.id else {
            XCTFail("Expected imported album summary")
            return
        }

        let didApply = await store.applyBatchEdits(
            albumID: albumID,
            draft: BatchEditDraft(albumArtist: "Various Artists", genre: "", year: 2024, comment: "Unified")
        )

        XCTAssertTrue(didApply)
        XCTAssertEqual(Set(store.tracks.map(\.tags.albumArtist)), ["Various Artists"])
        XCTAssertEqual(Set(store.tracks.map(\.tags.year)), [2024])
        XCTAssertEqual(Set(store.tracks.map(\.tags.comment)), ["Unified"])
        XCTAssertEqual(Set(store.tracks.map(\.tags.genre)), ["Original Genre"])
    }

    private func makeTrack(title: String, track: Int, disc: Int, albumTitle: String = "Album", artworkPath: String? = "Artwork/shared.jpg") -> MusicTrack {
        MusicTrack(
            id: UUID(),
            originalFileName: "\(title).mp3",
            relativeAudioPath: "Audio/\(title).mp3",
            relativeArtworkPath: artworkPath,
            format: .mp3,
            tags: TrackTagSnapshot(
                title: title,
                artist: "Artist",
                albumTitle: albumTitle,
                albumArtist: "Artist",
                trackNumber: track,
                discNumber: disc,
                year: 2024,
                genre: "",
                comment: ""
            ),
            importedAt: .now,
            editedAt: .now
        )
    }

    private func makeTemporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        temporaryDirectories.append(url)
        return url
    }

    private func makeSourceAudio(named name: String) -> URL {
        let directory = makeTemporaryDirectory()
        let url = directory.appendingPathComponent(name)
        try? Data("audio".utf8).write(to: url, options: .atomic)
        return url
    }

    private func contents(of directory: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
    }
}

private struct StubMetadataReader: AudioMetadataReading {
    let handler: (URL, AudioFormat, String) throws -> ImportedMetadata

    func read(from url: URL, format: AudioFormat, fallbackTitle: String) throws -> ImportedMetadata {
        try handler(url, format, fallbackTitle)
    }
}

private final class RecordingTagWriter: AudioTagWriting {
    var failNextWrite = false
    var failOnWriteNumber: Int?
    private(set) var writeCount = 0

    func write(tags: TrackTagSnapshot, artworkData: Data?, to url: URL, format: AudioFormat) throws {
        writeCount += 1
        if failNextWrite {
            failNextWrite = false
            throw TestError.writerFailed
        }
        if failOnWriteNumber == writeCount {
            throw TestError.writerFailed
        }
    }
}

private struct IdentityArtworkNormalizer: ArtworkNormalizing {
    func normalizedJPEGData(from data: Data, maxDimension: CGFloat) throws -> Data {
        data
    }
}

private enum TestError: Error {
    case writerFailed
}
