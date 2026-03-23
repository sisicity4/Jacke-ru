import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

import ID3TagEditor
import SFBAudioEngine
import SwiftConvenienceExtensions
import SwiftTaggerMP4

enum LibraryError: LocalizedError {
    case unsupportedFormat
    case importFailed(String)
    case trackNotFound
    case missingClipboardImage
    case backupNotFound
    case persistenceFailed(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat:
            return "対応していないファイル形式です。"
        case let .importFailed(message):
            return message
        case .trackNotFound:
            return "対象の曲が見つかりません。"
        case .missingClipboardImage:
            return "クリップボードに画像がありません。"
        case .backupNotFound:
            return "復元できるバックアップがありません。"
        case let .persistenceFailed(message):
            return "ライブラリの保存に失敗しました。\(message)"
        }
    }
}

struct ImportedMetadata {
    var tags: TrackTagSnapshot
    var artworkData: Data?
}

protocol AudioMetadataReading {
    func read(from url: URL, format: AudioFormat, fallbackTitle: String) throws -> ImportedMetadata
}

protocol AudioTagWriting {
    func write(tags: TrackTagSnapshot, artworkData: Data?, to url: URL, format: AudioFormat) throws
}

protocol ArtworkNormalizing {
    func normalizedJPEGData(from data: Data, maxDimension: CGFloat) throws -> Data
}

private extension ArtworkNormalizing {
    func normalizedJPEGData(from data: Data) throws -> Data {
        try normalizedJPEGData(from: data, maxDimension: 1600)
    }
}

protocol BackupServicing {
    @discardableResult
    func snapshot(for track: MusicTrack, libraryRoot: URL, backupDirectory: URL) throws -> URL?
    func latestBackup(for track: MusicTrack, backupDirectory: URL) -> URL?
    func backups(for track: MusicTrack, backupDirectory: URL) -> [URL]
    func trimBackups(for track: MusicTrack, backupDirectory: URL, keeping maxCount: Int)
}

struct TrackBackupEntry: Identifiable, Hashable, Sendable {
    let url: URL
    let createdAt: Date

    var id: URL { url }

    var label: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: createdAt)
    }
}

struct AudioImportService {
    static let supportedTypes: [UTType] = [
        UTType(filenameExtension: "mp3"),
        UTType(filenameExtension: "m4a"),
        UTType(filenameExtension: "flac"),
        UTType(filenameExtension: "wav"),
        UTType(filenameExtension: "wave")
    ].compactMap { $0 }
}

private struct ImportedTrackStage {
    let track: MusicTrack
    let createdFileURLs: [URL]
}

private struct TrackMutation {
    let trackID: UUID
    let tags: TrackTagSnapshot
    let artworkData: Data?
}

private struct ArtworkRollbackState {
    let trackID: UUID
    let originalRelativePath: String?
    let originalData: Data?
}

@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var tracks: [MusicTrack] = []
    @Published private(set) var duplicateIssues: [NearDuplicateIssue] = []
    @Published var isImporting = false
    @Published var lastError: String?
    @Published var bannerMessage: String?

    private let fileManager: FileManager
    private let metadataReader: any AudioMetadataReading
    private let tagWriter: any AudioTagWriting
    private let artworkNormalizer: any ArtworkNormalizing
    private let backupService: any BackupServicing
    private let maximumBackupCount = 10

    let rootURL: URL
    let audioDirectory: URL
    let artworkDirectory: URL
    let backupDirectory: URL
    let snapshotURL: URL

    init(
        rootURL: URL? = nil,
        fileManager: FileManager = .default,
        metadataReader: any AudioMetadataReading = AudioMetadataReader(),
        tagWriter: any AudioTagWriting = AudioTagWriter(),
        artworkNormalizer: any ArtworkNormalizing = ArtworkNormalizationService(),
        backupService: any BackupServicing = BackupService()
    ) {
        self.fileManager = fileManager
        self.metadataReader = metadataReader
        self.tagWriter = tagWriter
        self.artworkNormalizer = artworkNormalizer
        self.backupService = backupService

        let appSupport = rootURL ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("JackeruLibrary", isDirectory: true)
        self.rootURL = appSupport
        audioDirectory = appSupport.appendingPathComponent("Audio", isDirectory: true)
        artworkDirectory = appSupport.appendingPathComponent("Artwork", isDirectory: true)
        backupDirectory = appSupport.appendingPathComponent("Backups", isDirectory: true)
        snapshotURL = appSupport.appendingPathComponent("library.json")

        do {
            try createLibraryDirectories()
            try loadSnapshot()
        } catch {
            tracks = []
            duplicateIssues = []
            lastError = error.localizedDescription
        }
    }

    var albumSummaries: [AlbumSummary] {
        AlbumSummary.build(from: tracks)
    }

    var recentTracks: [MusicTrack] {
        tracks.sorted { $0.importedAt > $1.importedAt }.prefix(6).map { $0 }
    }

    var recentlyEditedTracks: [MusicTrack] {
        tracks.sorted { $0.editedAt > $1.editedAt }.prefix(6).map { $0 }
    }

    var incompleteAlbums: [AlbumSummary] {
        albumSummaries.filter { !$0.isComplete }
    }

    var completedAlbums: [AlbumSummary] {
        albumSummaries.filter(\.isComplete)
    }

    func album(id: String) -> AlbumSummary? {
        albumSummaries.first(where: { $0.id == id })
    }

    func track(id: UUID) -> MusicTrack? {
        tracks.first(where: { $0.id == id })
    }

    func hasBackup(for track: MusicTrack) -> Bool {
        backupService.latestBackup(for: track, backupDirectory: backupDirectory) != nil
    }

    func backups(for track: MusicTrack) -> [TrackBackupEntry] {
        backupService.backups(for: track, backupDirectory: backupDirectory).map { url in
            let createdAt = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return TrackBackupEntry(url: url, createdAt: createdAt)
        }
    }

    @discardableResult
    func applyArtworkToAlbum(_ data: Data, albumID: String) async -> Bool {
        guard let album = album(id: albumID) else { return false }
        do {
            let normalizedArtwork = try artworkNormalizer.normalizedJPEGData(from: data)
            let mutations = album.tracks.map {
                TrackMutation(trackID: $0.id, tags: $0.tags, artworkData: normalizedArtwork)
            }
            try commit(mutations: mutations)
            bannerMessage = "アルバム全体にアートワークを適用しました。"
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func importAudio(from urls: [URL]) async -> Bool {
        guard !urls.isEmpty else { return false }
        isImporting = true
        defer { isImporting = false }

        var importedTracks: [MusicTrack] = []
        var stagedFiles: [URL] = []

        do {
            for sourceURL in urls {
                let staged = try importTrackStage(from: sourceURL)
                importedTracks.append(staged.track)
                stagedFiles.append(contentsOf: staged.createdFileURLs)
            }

            let nextTracks = importedTracks + tracks
            try persistSnapshot(for: nextTracks)
            tracks = nextTracks
            recomputeDuplicateIssues()

            if !importedTracks.isEmpty {
                bannerMessage = "\(importedTracks.count)曲を取り込みました。"
            }
            return !importedTracks.isEmpty
        } catch {
            cleanupImportedFiles(stagedFiles)
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func saveEdits(trackID: UUID, draft: TrackEditorDraft) async -> Bool {
        guard let track = track(id: trackID) else {
            lastError = LibraryError.trackNotFound.localizedDescription
            return false
        }

        do {
            let normalizedTags = draft.tags.normalized()
            let artworkData = try normalizedArtworkData(for: track, incomingArtworkData: draft.artworkData)
            var mutations = [TrackMutation(trackID: trackID, tags: normalizedTags, artworkData: artworkData)]

            if draft.applyArtworkToAlbum,
               let artworkData,
               let album = album(id: track.albumGroupingKey) {
                let siblingMutations = album.tracks
                    .filter { $0.id != trackID }
                    .map { TrackMutation(trackID: $0.id, tags: $0.tags, artworkData: artworkData) }
                mutations.append(contentsOf: siblingMutations)
            }

            try commit(mutations: mutations)
            bannerMessage = "タグを保存しました。"
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func applyBatchEdits(albumID: String, draft: BatchEditDraft) async -> Bool {
        guard draft.hasChanges, let album = album(id: albumID) else { return false }

        do {
            let mutations = album.tracks.map { track -> TrackMutation in
                var nextTags = track.tags
                if let albumArtist = draft.albumArtist.nonEmpty {
                    nextTags.albumArtist = albumArtist
                }
                if let genre = draft.genre.nonEmpty {
                    nextTags.genre = genre
                }
                if let year = draft.year {
                    nextTags.year = year
                }
                if let comment = draft.comment.nonEmpty {
                    nextTags.comment = comment
                }
                return TrackMutation(trackID: track.id, tags: nextTags.normalized(), artworkData: try? normalizedArtworkData(for: track, incomingArtworkData: nil))
            }

            try commit(mutations: mutations)
            bannerMessage = "アルバム全体にバッチ編集を適用しました。"
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func restoreLatestBackup(for trackID: UUID) async -> Bool {
        guard let track = track(id: trackID) else {
            lastError = LibraryError.trackNotFound.localizedDescription
            return false
        }
        guard let backupURL = backupService.latestBackup(for: track, backupDirectory: backupDirectory) else {
            lastError = LibraryError.backupNotFound.localizedDescription
            return false
        }
        return await restoreBackup(for: trackID, backupURL: backupURL)
    }

    @discardableResult
    func restoreBackup(for trackID: UUID, backupURL: URL) async -> Bool {
        guard let track = track(id: trackID) else {
            lastError = LibraryError.trackNotFound.localizedDescription
            return false
        }

        do {
            let liveURL = rootURL.appendingPathComponent(track.relativeAudioPath)
            let currentAudioData = try Data(contentsOf: liveURL)
            let originalArtworkState = captureArtworkState(for: track)

            do {
                try replaceFile(at: liveURL, with: backupURL)
                let restoredMetadata = try metadataReader.read(from: liveURL, format: track.format, fallbackTitle: track.fileStem)
                let restoredArtwork = try restoredMetadata.artworkData.map { try artworkNormalizer.normalizedJPEGData(from: $0) }
                let restoredTrack = track.updated(
                    tags: restoredMetadata.tags.normalized(),
                    artworkPath: restoredArtwork == nil ? nil : artworkRelativePath(for: track.id),
                    editedAt: Date()
                )

                try applyArtworkState(restoredArtwork, to: track.id)

                var nextTracks = tracks
                if let index = nextTracks.firstIndex(where: { $0.id == trackID }) {
                    nextTracks[index] = restoredTrack
                }
                try persistSnapshot(for: nextTracks)
                tracks = nextTracks
                recomputeDuplicateIssues()
                bannerMessage = "最新バックアップを復元しました。"
                return true
            } catch {
                try? currentAudioData.write(to: liveURL, options: .atomic)
                restoreArtworkStates([originalArtworkState])
                throw error
            }
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func imageFromClipboardData() throws -> Data {
        if let image = UIPasteboard.general.image, let png = image.pngData() {
            return png
        }
        if let jpeg = UIPasteboard.general.data(forPasteboardType: UTType.jpeg.identifier) {
            return jpeg
        }
        if let png = UIPasteboard.general.data(forPasteboardType: UTType.png.identifier) {
            return png
        }
        throw LibraryError.missingClipboardImage
    }

    func filteredAlbums(query: String, filter: ShelfFilter) -> [AlbumSummary] {
        albumSummaries.filter { album in
            let passesFilter: Bool
            switch filter {
            case .all:
                passesFilter = true
            case .completed:
                passesFilter = album.isComplete
            case .incomplete:
                passesFilter = !album.isComplete
            case .recent:
                passesFilter = album.importedAt > Calendar.current.date(byAdding: .day, value: -14, to: .now) ?? .distantPast
            }

            let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !q.isEmpty else { return passesFilter }
            let matched = album.title.localizedCaseInsensitiveContains(q) ||
                album.artist.localizedCaseInsensitiveContains(q) ||
                album.tracks.contains {
                    $0.tags.title.localizedCaseInsensitiveContains(q) || $0.originalFileName.localizedCaseInsensitiveContains(q)
                }
            return passesFilter && matched
        }
    }

    func clearBanner() {
        bannerMessage = nil
    }

    func clearError() {
        lastError = nil
    }

    private func createLibraryDirectories() throws {
        try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: artworkDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
    }

    private func importTrackStage(from sourceURL: URL) throws -> ImportedTrackStage {
        let accessing = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessing {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        let fileExtension = sourceURL.pathExtension.lowercased()
        guard let format = AudioFormat(fileExtension: fileExtension) else {
            throw LibraryError.unsupportedFormat
        }

        let newID = UUID()
        let audioFileName = "\(newID.uuidString).\(format.fileExtension)"
        let destinationURL = audioDirectory.appendingPathComponent(audioFileName)
        let fallbackTitle = sourceURL.deletingPathExtension().lastPathComponent

        var createdFiles: [URL] = []

        try fileManager.copyItem(at: sourceURL, to: destinationURL)
        createdFiles.append(destinationURL)

        do {
            var metadata = try metadataReader.read(from: destinationURL, format: format, fallbackTitle: fallbackTitle)
            metadata.tags = metadata.tags.normalized()

            let normalizedArtwork = try metadata.artworkData.map { try artworkNormalizer.normalizedJPEGData(from: $0) }
            let artworkPath = try normalizedArtwork.map {
                let relativePath = artworkRelativePath(for: newID)
                let absoluteURL = rootURL.appendingPathComponent(relativePath)
                try $0.write(to: absoluteURL, options: Data.WritingOptions.atomic)
                createdFiles.append(absoluteURL)
                return relativePath
            }

            try tagWriter.write(tags: metadata.tags, artworkData: normalizedArtwork, to: destinationURL, format: format)

            let now = Date()
            let track = MusicTrack(
                id: newID,
                originalFileName: sourceURL.lastPathComponent,
                relativeAudioPath: "Audio/\(audioFileName)",
                relativeArtworkPath: artworkPath,
                format: format,
                tags: metadata.tags,
                importedAt: now,
                editedAt: now
            )
            return ImportedTrackStage(track: track, createdFileURLs: createdFiles)
        } catch {
            cleanupImportedFiles(createdFiles)
            throw error
        }
    }

    private func normalizedArtworkData(for track: MusicTrack, incomingArtworkData: Data?) throws -> Data? {
        if let incomingArtworkData {
            return try artworkNormalizer.normalizedJPEGData(from: incomingArtworkData)
        }

        guard let existingArtworkPath = track.relativeArtworkPath else {
            return nil
        }

        let existingURL = rootURL.appendingPathComponent(existingArtworkPath)
        return try Data(contentsOf: existingURL)
    }

    private func commit(mutations: [TrackMutation]) throws {
        let deduplicatedMutations = Dictionary(mutations.map { ($0.trackID, $0) }, uniquingKeysWith: { _, newest in newest })
            .values
            .sorted { lhs, rhs in lhs.trackID.uuidString < rhs.trackID.uuidString }
        guard !deduplicatedMutations.isEmpty else { return }

        var backupURLs: [UUID: URL] = [:]
        var originalArtworkStates: [ArtworkRollbackState] = []

        for mutation in deduplicatedMutations {
            guard let track = track(id: mutation.trackID) else {
                throw LibraryError.trackNotFound
            }
            originalArtworkStates.append(captureArtworkState(for: track))
            if let backupURL = try backupService.snapshot(for: track, libraryRoot: rootURL, backupDirectory: backupDirectory) {
                backupURLs[track.id] = backupURL
            }
        }

        do {
            try writeAudioFiles(for: deduplicatedMutations)
            try persistArtworkFiles(for: deduplicatedMutations)

            let nextTracks = applyMutationsToTracks(deduplicatedMutations, base: tracks)
            try persistSnapshot(for: nextTracks)
            tracks = nextTracks
            recomputeDuplicateIssues()

            for mutation in deduplicatedMutations {
                if let track = track(id: mutation.trackID) {
                    backupService.trimBackups(for: track, backupDirectory: backupDirectory, keeping: maximumBackupCount)
                }
            }
        } catch {
            rollbackAudioFiles(from: backupURLs)
            restoreArtworkStates(originalArtworkStates)
            throw error
        }
    }

    private func writeAudioFiles(for mutations: [TrackMutation]) throws {
        for mutation in mutations {
            guard let track = track(id: mutation.trackID) else {
                throw LibraryError.trackNotFound
            }
            let audioURL = rootURL.appendingPathComponent(track.relativeAudioPath)
            try tagWriter.write(tags: mutation.tags, artworkData: mutation.artworkData, to: audioURL, format: track.format)
        }
    }

    private func persistArtworkFiles(for mutations: [TrackMutation]) throws {
        for mutation in mutations {
            try applyArtworkState(mutation.artworkData, to: mutation.trackID)
        }
    }

    private func applyArtworkState(_ artworkData: Data?, to trackID: UUID) throws {
        let relativePath = artworkRelativePath(for: trackID)
        let absoluteURL = rootURL.appendingPathComponent(relativePath)
        if let artworkData {
            try artworkData.write(to: absoluteURL, options: .atomic)
        } else if fileManager.fileExists(atPath: absoluteURL.path) {
            try fileManager.removeItem(at: absoluteURL)
        }
    }

    private func applyMutationsToTracks(_ mutations: [TrackMutation], base: [MusicTrack]) -> [MusicTrack] {
        var nextTracks = base
        let timestamp = Date()

        for mutation in mutations {
            guard let index = nextTracks.firstIndex(where: { $0.id == mutation.trackID }) else { continue }
            let artworkPath = mutation.artworkData == nil ? nil : artworkRelativePath(for: mutation.trackID)
            nextTracks[index] = nextTracks[index].updated(tags: mutation.tags, artworkPath: artworkPath, editedAt: timestamp)
        }

        return nextTracks
    }

    private func captureArtworkState(for track: MusicTrack) -> ArtworkRollbackState {
        guard let relativePath = track.relativeArtworkPath else {
            return ArtworkRollbackState(trackID: track.id, originalRelativePath: nil, originalData: nil)
        }
        let url = rootURL.appendingPathComponent(relativePath)
        let data = try? Data(contentsOf: url)
        return ArtworkRollbackState(trackID: track.id, originalRelativePath: relativePath, originalData: data)
    }

    private func rollbackAudioFiles(from backups: [UUID: URL]) {
        for (trackID, backupURL) in backups {
            guard let track = track(id: trackID) else { continue }
            let liveURL = rootURL.appendingPathComponent(track.relativeAudioPath)
            try? replaceFile(at: liveURL, with: backupURL)
        }
    }

    private func restoreArtworkStates(_ states: [ArtworkRollbackState]) {
        for state in states {
            let fallbackRelativePath = artworkRelativePath(for: state.trackID)
            let path = state.originalRelativePath ?? fallbackRelativePath
            let url = rootURL.appendingPathComponent(path)

            if let originalData = state.originalData {
                try? originalData.write(to: url, options: .atomic)
            } else if fileManager.fileExists(atPath: url.path) {
                try? fileManager.removeItem(at: url)
            }
        }
    }

    private func replaceFile(at liveURL: URL, with replacementURL: URL) throws {
        if fileManager.fileExists(atPath: liveURL.path) {
            try fileManager.removeItem(at: liveURL)
        }
        try fileManager.copyItem(at: replacementURL, to: liveURL)
    }

    private func artworkRelativePath(for trackID: UUID) -> String {
        "Artwork/\(trackID.uuidString).jpg"
    }

    private func cleanupImportedFiles(_ urls: [URL]) {
        let uniqueURLs = Array(Set(urls))
        for url in uniqueURLs {
            if fileManager.fileExists(atPath: url.path) {
                try? fileManager.removeItem(at: url)
            }
        }
    }

    private func loadSnapshot() throws {
        guard fileManager.fileExists(atPath: snapshotURL.path) else {
            tracks = []
            duplicateIssues = []
            return
        }

        do {
            let data = try Data(contentsOf: snapshotURL)
            let snapshot = try JSONDecoder.pretty.decode(LibrarySnapshot.self, from: data)
            tracks = snapshot.tracks
            recomputeDuplicateIssues()
        } catch {
            throw LibraryError.persistenceFailed(error.localizedDescription)
        }
    }

    private func persistSnapshot(for tracks: [MusicTrack]) throws {
        do {
            let snapshot = LibrarySnapshot(tracks: tracks)
            let data = try JSONEncoder.pretty.encode(snapshot)
            try data.write(to: snapshotURL, options: .atomic)
        } catch {
            throw LibraryError.persistenceFailed(error.localizedDescription)
        }
    }

    private func recomputeDuplicateIssues() {
        let albums = albumSummaries
        var issues: [NearDuplicateIssue] = []

        for lhsIndex in albums.indices {
            for rhsIndex in albums.index(after: lhsIndex)..<albums.endIndex {
                let lhs = albums[lhsIndex]
                let rhs = albums[rhsIndex]
                let sameArtist = lhs.artist.foldedForMatching == rhs.artist.foldedForMatching
                let artistSimilarity = similarityScore(lhs.artist.foldedForMatching, rhs.artist.foldedForMatching)
                guard sameArtist || artistSimilarity >= 0.82 else { continue }

                let left = lhs.title.foldedForMatching
                let right = rhs.title.foldedForMatching
                if left == right || left.isEmpty || right.isEmpty { continue }

                let distance = levenshteinDistance(left, right)
                let longestCount = max(left.count, right.count)
                let dice = bigramDiceCoefficient(left, right)
                let sortedTokenSimilarity = similarityScore(sortedTokenKey(lhs.title), sortedTokenKey(rhs.title))
                let isNearDuplicate = left.contains(right)
                    || right.contains(left)
                    || Double(distance) / Double(longestCount) <= 0.25
                    || dice >= 0.72
                    || sortedTokenSimilarity >= 0.84

                if isNearDuplicate {
                    issues.append(
                        NearDuplicateIssue(
                            id: "\(lhs.id)|\(rhs.id)",
                            leftAlbumID: lhs.id,
                            rightAlbumID: rhs.id,
                            message: "\(lhs.artist): \"\(lhs.title)\" と \"\(rhs.title)\" は表記ゆれ候補"
                        )
                    )
                }
            }
        }

        duplicateIssues = issues
    }

    private func levenshteinDistance(_ lhs: String, _ rhs: String) -> Int {
        let lhsCharacters = Array(lhs)
        let rhsCharacters = Array(rhs)
        var distances = Array(0...rhsCharacters.count)

        for (lhsIndex, lhsCharacter) in lhsCharacters.enumerated() {
            var previous = distances[0]
            distances[0] = lhsIndex + 1

            for (rhsIndex, rhsCharacter) in rhsCharacters.enumerated() {
                let current = distances[rhsIndex + 1]
                if lhsCharacter == rhsCharacter {
                    distances[rhsIndex + 1] = previous
                } else {
                    distances[rhsIndex + 1] = min(previous, distances[rhsIndex], current) + 1
                }
                previous = current
            }
        }

        return distances[rhsCharacters.count]
    }

    private func sortedTokenKey(_ text: String) -> String {
        text
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .sorted()
            .joined(separator: " ")
    }

    private func similarityScore(_ lhs: String, _ rhs: String) -> Double {
        guard !lhs.isEmpty, !rhs.isEmpty else { return 0 }
        if lhs == rhs { return 1 }
        let distance = levenshteinDistance(lhs, rhs)
        return 1 - (Double(distance) / Double(max(lhs.count, rhs.count)))
    }

    private func bigramDiceCoefficient(_ lhs: String, _ rhs: String) -> Double {
        let lhsPairs = bigrams(for: lhs)
        let rhsPairs = bigrams(for: rhs)
        guard !lhsPairs.isEmpty, !rhsPairs.isEmpty else { return 0 }
        let overlap = lhsPairs.intersection(rhsPairs).count
        return (2 * Double(overlap)) / Double(lhsPairs.count + rhsPairs.count)
    }

    private func bigrams(for text: String) -> Set<String> {
        let characters = Array(text)
        guard characters.count > 1 else { return Set([text]) }
        return Set((0..<(characters.count - 1)).map { "\(characters[$0])\(characters[$0 + 1])" })
    }
}

struct AudioMetadataReader: AudioMetadataReading {
    func read(from url: URL, format: AudioFormat, fallbackTitle: String) throws -> ImportedMetadata {
        switch format {
        case .mp3:
            return try readMP3(from: url, fallbackTitle: fallbackTitle)
        case .m4a:
            return try readM4A(from: url, fallbackTitle: fallbackTitle)
        case .flac, .wav:
            return try readTaggedAudio(from: url, fallbackTitle: fallbackTitle)
        }
    }

    private func readMP3(from url: URL, fallbackTitle: String) throws -> ImportedMetadata {
        let editor = ID3TagEditor()
        guard let tag = try editor.read(from: url.path) else {
            return ImportedMetadata(tags: .empty.withFallbackTitle(fallbackTitle), artworkData: nil)
        }
        let reader = ID3TagContentReader(id3Tag: tag)
        let pictureData = reader.attachedPictures()
            .first(where: { $0.type == .frontCover })?.picture ?? reader.attachedPictures().first?.picture
        let comment = reader.comments().first?.content ?? ""
        let tags = TrackTagSnapshot(
            title: reader.title() ?? fallbackTitle,
            artist: reader.artist() ?? "",
            albumTitle: reader.album() ?? "",
            albumArtist: reader.albumArtist() ?? "",
            trackNumber: reader.trackPosition()?.position,
            discNumber: reader.discPosition()?.position,
            year: reader.recordingYear(),
            genre: reader.genre()?.description ?? "",
            comment: comment
        )
        return ImportedMetadata(tags: tags, artworkData: pictureData)
    }

    private func readM4A(from url: URL, fallbackTitle: String) throws -> ImportedMetadata {
        let mp4File = try Mp4File(location: url)
        let tag = try Tag(mp4File: mp4File)
        let artworkData = tag.coverArt?.jpegData(compressionQuality: 1.0)
        let year = tag.recordingDate.map { Calendar(identifier: .gregorian).component(.year, from: $0) }
        let tags = TrackTagSnapshot(
            title: tag.title ?? fallbackTitle,
            artist: tag.artist ?? "",
            albumTitle: tag.album ?? "",
            albumArtist: tag.albumArtist ?? "",
            trackNumber: tag.trackNumber.index > 0 ? tag.trackNumber.index : nil,
            discNumber: tag.discNumber.index > 0 ? tag.discNumber.index : nil,
            year: year,
            genre: tag.customGenre ?? "",
            comment: tag.comment ?? ""
        )
        return ImportedMetadata(tags: tags, artworkData: artworkData)
    }

    private func readTaggedAudio(from url: URL, fallbackTitle: String) throws -> ImportedMetadata {
        let audioFile = try AudioFile(readingPropertiesAndMetadataFrom: url)
        let metadata = audioFile.metadata
        let artworkData = metadata.attachedPictures
            .first(where: { $0.type == .frontCover })?.imageData ?? metadata.attachedPictures.first?.imageData
        let tags = TrackTagSnapshot(
            title: metadata.title ?? fallbackTitle,
            artist: metadata.artist ?? "",
            albumTitle: metadata.albumTitle ?? "",
            albumArtist: metadata.albumArtist ?? "",
            trackNumber: metadata.trackNumber,
            discNumber: metadata.discNumber,
            year: metadata.releaseDate.flatMap(extractYear(from:)),
            genre: metadata.genre ?? "",
            comment: metadata.comment ?? ""
        )
        return ImportedMetadata(tags: tags, artworkData: artworkData)
    }

    private func extractYear(from releaseDate: String) -> Int? {
        Int(releaseDate.prefix(4))
    }
}

struct AudioTagWriter: AudioTagWriting {
    func write(tags: TrackTagSnapshot, artworkData: Data?, to url: URL, format: AudioFormat) throws {
        switch format {
        case .mp3:
            try writeMP3(tags: tags, artworkData: artworkData, to: url)
        case .m4a:
            try writeM4A(tags: tags, artworkData: artworkData, to: url)
        case .flac, .wav:
            try writeTaggedAudio(tags: tags, artworkData: artworkData, to: url)
        }
    }

    private func writeMP3(tags: TrackTagSnapshot, artworkData: Data?, to url: URL) throws {
        let editor = ID3TagEditor()
        if let existingTag = try editor.read(from: url.path) {
            update(existingTag: existingTag, with: tags, artworkData: artworkData)
            try editor.write(tag: existingTag, to: url.path)
        } else {
            let tag = buildNewMP3Tag(tags: tags, artworkData: artworkData)
            try editor.write(tag: tag, to: url.path)
        }
    }

    private func update(existingTag: ID3Tag, with tags: TrackTagSnapshot, artworkData: Data?) {
        setStringFrame(.title, content: tags.title.nonEmpty, in: existingTag)
        setStringFrame(.artist, content: tags.artist.nonEmpty, in: existingTag)
        setStringFrame(.album, content: tags.albumTitle.nonEmpty, in: existingTag)
        setStringFrame(.albumArtist, content: tags.albumArtist.nonEmpty, in: existingTag)

        if let trackNumber = tags.trackNumber {
            existingTag.frames[.trackPosition] = ID3FramePartOfTotal(part: trackNumber, total: nil)
        } else {
            existingTag.frames.removeValue(forKey: .trackPosition)
        }

        if let discNumber = tags.discNumber {
            existingTag.frames[.discPosition] = ID3FramePartOfTotal(part: discNumber, total: nil)
        } else {
            existingTag.frames.removeValue(forKey: .discPosition)
        }

        if let year = tags.year {
            existingTag.frames[.recordingYear] = ID3FrameWithIntegerContent(value: year)
        } else {
            existingTag.frames.removeValue(forKey: .recordingYear)
        }

        if let genre = tags.genre.nonEmpty {
            existingTag.frames[.genre] = ID3FrameGenre(genre: .other, description: genre)
        } else {
            existingTag.frames.removeValue(forKey: .genre)
        }

        removeFrames(matching: {
            if case .comment(_) = $0 {
                return true
            }
            return false
        }, from: existingTag)
        if let comment = tags.comment.nonEmpty {
            existingTag.frames[.comment(.eng)] = ID3FrameWithLocalizedContent(
                language: .eng,
                contentDescription: "",
                content: comment
            )
        }

        removeFrames(matching: {
            if case .attachedPicture(_) = $0 {
                return true
            }
            return false
        }, from: existingTag)
        if let artworkData {
            existingTag.frames[.attachedPicture(.frontCover)] = ID3FrameAttachedPicture(
                picture: artworkData,
                type: .frontCover,
                format: .jpeg
            )
        }
    }

    private func buildNewMP3Tag(tags: TrackTagSnapshot, artworkData: Data?) -> ID3Tag {
        var builder = ID32v3TagBuilder()
            .title(frame: ID3FrameWithStringContent(content: tags.title))
            .artist(frame: ID3FrameWithStringContent(content: tags.artist))
            .album(frame: ID3FrameWithStringContent(content: tags.albumTitle))
            .albumArtist(frame: ID3FrameWithStringContent(content: tags.albumArtist))

        if let trackNumber = tags.trackNumber {
            builder = builder.trackPosition(frame: ID3FramePartOfTotal(part: trackNumber, total: nil))
        }
        if let discNumber = tags.discNumber {
            builder = builder.discPosition(frame: ID3FramePartOfTotal(part: discNumber, total: nil))
        }
        if let year = tags.year {
            builder = builder.recordingYear(frame: ID3FrameWithIntegerContent(value: year))
        }
        if let genre = tags.genre.nonEmpty {
            builder = builder.genre(frame: ID3FrameGenre(genre: .other, description: genre))
        }
        if let comment = tags.comment.nonEmpty {
            builder = builder.comment(
                language: .eng,
                frame: ID3FrameWithLocalizedContent(language: .eng, contentDescription: "", content: comment)
            )
        }
        if let artworkData {
            builder = builder.attachedPicture(
                pictureType: .frontCover,
                frame: ID3FrameAttachedPicture(picture: artworkData, type: .frontCover, format: .jpeg)
            )
        }
        return builder.build()
    }

    private func removeFrames(matching predicate: (FrameName) -> Bool, from tag: ID3Tag) {
        let matchingKeys = tag.frames.keys.filter(predicate)
        for key in matchingKeys {
            tag.frames.removeValue(forKey: key)
        }
    }

    private func setStringFrame(_ frameName: FrameName, content: String?, in tag: ID3Tag) {
        if let content {
            tag.frames[frameName] = ID3FrameWithStringContent(content: content)
        } else {
            tag.frames.removeValue(forKey: frameName)
        }
    }

    private func writeM4A(tags: TrackTagSnapshot, artworkData: Data?, to url: URL) throws {
        let file = try Mp4File(location: url)
        var tag = try Tag(mp4File: file)

        tag.title = tags.title.nonEmpty
        tag.artist = tags.artist.nonEmpty
        tag.album = tags.albumTitle.nonEmpty
        tag.albumArtist = tags.albumArtist.nonEmpty
        tag.customGenre = tags.genre.nonEmpty
        tag.comment = tags.comment.nonEmpty
        tag.trackNumber = IntIndex(index: tags.trackNumber ?? 0, total: nil)
        tag.discNumber = IntIndex(index: tags.discNumber ?? 0, total: nil)

        if let year = tags.year {
            var components = DateComponents()
            components.year = year
            components.month = 1
            components.day = 1
            tag.recordingDate = Calendar(identifier: .gregorian).date(from: components)
        } else {
            tag.recordingDate = nil
        }

        if let artworkData {
            let temporaryArtwork = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            try artworkData.write(to: temporaryArtwork, options: .atomic)
            try tag.setCoverArt(location: temporaryArtwork)
            try? FileManager.default.removeItem(at: temporaryArtwork)
        } else {
            try? tag.removeCoverArt()
        }

        let temporaryOutput = url.deletingLastPathComponent().appendingPathComponent(UUID().uuidString + ".m4a")
        try file.write(tag: tag, to: temporaryOutput)
        _ = try FileManager.default.replaceItemAt(url, withItemAt: temporaryOutput)
    }

    private func writeTaggedAudio(tags: TrackTagSnapshot, artworkData: Data?, to url: URL) throws {
        let audioFile = try AudioFile(readingPropertiesAndMetadataFrom: url)
        let metadata = audioFile.metadata

        metadata.title = tags.title.nonEmpty
        metadata.artist = tags.artist.nonEmpty
        metadata.albumTitle = tags.albumTitle.nonEmpty
        metadata.albumArtist = tags.albumArtist.nonEmpty
        metadata.genre = tags.genre.nonEmpty
        metadata.comment = tags.comment.nonEmpty
        metadata.trackNumber = tags.trackNumber
        metadata.discNumber = tags.discNumber
        metadata.releaseDate = tags.year.map(String.init)

        metadata.removeAllAttachedPictures()
        if let artworkData {
            metadata.attachPicture(AttachedPicture(imageData: artworkData, type: .frontCover))
        }

        audioFile.metadata = metadata
        try audioFile.writeMetadata()
    }
}

struct ArtworkNormalizationService: ArtworkNormalizing {
    func normalizedJPEGData(from data: Data, maxDimension: CGFloat = 1600) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let original = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else {
            throw LibraryError.importFailed("画像を読み込めませんでした。")
        }

        let edge = min(original.width, original.height)
        let cropRect = CGRect(
            x: (original.width - edge) / 2,
            y: (original.height - edge) / 2,
            width: edge,
            height: edge
        )
        guard let cropped = original.cropping(to: cropRect) else {
            throw LibraryError.importFailed("画像を正方形に切り出せませんでした。")
        }

        let targetDimension = Int(min(CGFloat(edge), maxDimension))
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: targetDimension,
            height: targetDimension,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else {
            throw LibraryError.importFailed("画像変換コンテキストを作れませんでした。")
        }

        context.interpolationQuality = .high
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: targetDimension, height: targetDimension))
        guard let output = context.makeImage() else {
            throw LibraryError.importFailed("画像変換に失敗しました。")
        }

        let mutableData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(mutableData, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw LibraryError.importFailed("JPEG 変換に失敗しました。")
        }

        let properties: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.88
        ]
        CGImageDestinationAddImage(destination, output, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw LibraryError.importFailed("JPEG 生成に失敗しました。")
        }
        return mutableData as Data
    }
}

struct BackupService: BackupServicing {
    private func timestampString() -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: .now)
    }

    @discardableResult
    func snapshot(for track: MusicTrack, libraryRoot: URL, backupDirectory: URL) throws -> URL? {
        let liveURL = libraryRoot.appendingPathComponent(track.relativeAudioPath)
        guard FileManager.default.fileExists(atPath: liveURL.path) else { return nil }
        let trackBackupDirectory = backupDirectory.appendingPathComponent(track.id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: trackBackupDirectory, withIntermediateDirectories: true)
        let fileName = "\(timestampString())-\(UUID().uuidString).\(track.format.fileExtension)"
        let targetURL = trackBackupDirectory.appendingPathComponent(fileName)
        try FileManager.default.copyItem(at: liveURL, to: targetURL)
        return targetURL
    }

    func latestBackup(for track: MusicTrack, backupDirectory: URL) -> URL? {
        backups(for: track, backupDirectory: backupDirectory).first
    }

    func backups(for track: MusicTrack, backupDirectory: URL) -> [URL] {
        let trackBackupDirectory = backupDirectory.appendingPathComponent(track.id.uuidString, isDirectory: true)
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: trackBackupDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return items.sorted { lhs, rhs in
            let lhsDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rhsDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lhsDate > rhsDate
        }
    }

    func trimBackups(for track: MusicTrack, backupDirectory: URL, keeping maxCount: Int) {
        let trackBackupDirectory = backupDirectory.appendingPathComponent(track.id.uuidString, isDirectory: true)
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: trackBackupDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        let staleItems = items.sorted { lhs, rhs in
            let lhsDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rhsDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lhsDate > rhsDate
        }.dropFirst(maxCount)

        for item in staleItems {
            try? FileManager.default.removeItem(at: item)
        }
    }
}

private extension JSONEncoder {
    static var pretty: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private extension JSONDecoder {
    static var pretty: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

private extension TrackTagSnapshot {
    func withFallbackTitle(_ fallback: String) -> TrackTagSnapshot {
        var copy = self
        if copy.title.isEmpty {
            copy.title = fallback
        }
        return copy
    }
}
