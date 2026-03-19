import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

import ID3TagEditor
import SwiftConvenienceExtensions
import SwiftTaggerMP4

enum LibraryError: LocalizedError {
    case unsupportedFormat
    case importFailed(String)
    case trackNotFound
    case missingClipboardImage
    case backupNotFound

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
        }
    }
}

struct ImportedMetadata {
    var tags: TrackTagSnapshot
    var artworkData: Data?
}

struct AudioImportService {
    static let supportedTypes: [UTType] = [
        UTType(filenameExtension: "mp3"),
        UTType(filenameExtension: "m4a")
    ].compactMap { $0 }
}

@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var tracks: [MusicTrack] = []
    @Published private(set) var duplicateIssues: [NearDuplicateIssue] = []
    @Published var isImporting = false
    @Published var lastError: String?
    @Published var bannerMessage: String?

    private let fileManager = FileManager.default
    private let metadataReader = AudioMetadataReader()
    private let tagWriter = AudioTagWriter()
    private let artworkNormalizer = ArtworkNormalizationService()
    private let backupService = BackupService()

    let rootURL: URL
    let audioDirectory: URL
    let artworkDirectory: URL
    let backupDirectory: URL
    let snapshotURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        rootURL = appSupport.appendingPathComponent("JackeruLibrary", isDirectory: true)
        audioDirectory = rootURL.appendingPathComponent("Audio", isDirectory: true)
        artworkDirectory = rootURL.appendingPathComponent("Artwork", isDirectory: true)
        backupDirectory = rootURL.appendingPathComponent("Backups", isDirectory: true)
        snapshotURL = rootURL.appendingPathComponent("library.json")

        try? fileManager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: artworkDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        loadSnapshot()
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

    func applyArtworkToAlbum(_ data: Data, albumID: String) async {
        guard let album = album(id: albumID) else { return }
        do {
            for (index, track) in album.tracks.enumerated() {
                try applyArtworkData(data, to: track.id, persist: index == album.tracks.count - 1)
            }
            bannerMessage = "アルバム全体にアートワークを適用しました。"
        } catch {
            lastError = error.localizedDescription
        }
    }

    func importAudio(from urls: [URL]) async {
        guard !urls.isEmpty else { return }
        isImporting = true
        defer { isImporting = false }

        do {
            var newTracks: [MusicTrack] = []
            for sourceURL in urls {
                let accessing = sourceURL.startAccessingSecurityScopedResource()
                defer {
                    if accessing {
                        sourceURL.stopAccessingSecurityScopedResource()
                    }
                }

                let fileExtension = sourceURL.pathExtension.lowercased()
                guard let format = AudioFormat(fileExtension: fileExtension) else {
                    continue
                }

                let newID = UUID()
                let audioFileName = "\(newID.uuidString).\(format.fileExtension)"
                let destinationURL = audioDirectory.appendingPathComponent(audioFileName)
                if fileManager.fileExists(atPath: destinationURL.path) {
                    try fileManager.removeItem(at: destinationURL)
                }
                try fileManager.copyItem(at: sourceURL, to: destinationURL)

                var metadata = try metadataReader.read(from: destinationURL, format: format, fallbackTitle: sourceURL.deletingPathExtension().lastPathComponent)
                metadata.tags = metadata.tags.normalized()

                var artworkPath: String?
                var normalizedArtworkData: Data?
                if let artworkData = metadata.artworkData {
                    normalizedArtworkData = try artworkNormalizer.normalizedJPEGData(from: artworkData)
                    let saved = try saveArtworkData(normalizedArtworkData!, name: newID.uuidString)
                    artworkPath = saved
                }

                try tagWriter.write(
                    tags: metadata.tags,
                    artworkData: normalizedArtworkData,
                    to: destinationURL,
                    format: format
                )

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
                newTracks.append(track)
            }
            tracks.insert(contentsOf: newTracks, at: 0)
            persistSnapshot()
            recomputeDuplicateIssues()
            if !newTracks.isEmpty {
                bannerMessage = "\(newTracks.count)曲を取り込みました。"
            }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func saveEdits(trackID: UUID, draft: TrackEditorDraft) async {
        guard let index = tracks.firstIndex(where: { $0.id == trackID }) else {
            lastError = LibraryError.trackNotFound.localizedDescription
            return
        }

        do {
            var track = tracks[index]
            let normalizedTags = draft.tags.normalized()
            let audioURL = rootURL.appendingPathComponent(track.relativeAudioPath)
            try backupService.snapshot(for: track, libraryRoot: rootURL, backupDirectory: backupDirectory)

            var artworkPath = track.relativeArtworkPath
            var artworkData: Data?
            if let incomingArtwork = draft.artworkData {
                let normalizedArtwork = try artworkNormalizer.normalizedJPEGData(from: incomingArtwork)
                artworkPath = try saveArtworkData(normalizedArtwork, name: track.id.uuidString)
                artworkData = normalizedArtwork
            } else if let existingArtworkPath = track.relativeArtworkPath {
                let existingURL = rootURL.appendingPathComponent(existingArtworkPath)
                artworkData = try? Data(contentsOf: existingURL)
            }

            try tagWriter.write(tags: normalizedTags, artworkData: artworkData, to: audioURL, format: track.format)

            track.tags = normalizedTags
            track.relativeArtworkPath = artworkPath
            track.editedAt = Date()
            tracks[index] = track

            if draft.applyArtworkToAlbum, let album = album(id: track.albumGroupingKey), let artworkPath {
                let artURL = rootURL.appendingPathComponent(artworkPath)
                let normalizedArtwork = try Data(contentsOf: artURL)
                for albumTrack in album.tracks where albumTrack.id != track.id {
                    try applyArtworkData(normalizedArtwork, to: albumTrack.id, persist: false)
                    if let albumIndex = tracks.firstIndex(where: { $0.id == albumTrack.id }) {
                        tracks[albumIndex].relativeArtworkPath = artworkPath
                        tracks[albumIndex].editedAt = Date()
                    }
                }
            }

            persistSnapshot()
            recomputeDuplicateIssues()
            bannerMessage = "タグを保存しました。"
        } catch {
            lastError = error.localizedDescription
        }
    }

    func applyArtworkData(_ data: Data, to trackID: UUID, persist shouldPersist: Bool = true) throws {
        guard let index = tracks.firstIndex(where: { $0.id == trackID }) else {
            throw LibraryError.trackNotFound
        }
        var track = tracks[index]
        let normalizedArtwork = try artworkNormalizer.normalizedJPEGData(from: data)
        let artworkPath = try saveArtworkData(normalizedArtwork, name: track.id.uuidString)
        let audioURL = rootURL.appendingPathComponent(track.relativeAudioPath)
        try backupService.snapshot(for: track, libraryRoot: rootURL, backupDirectory: backupDirectory)
        try tagWriter.write(tags: track.tags, artworkData: normalizedArtwork, to: audioURL, format: track.format)
        track.relativeArtworkPath = artworkPath
        track.editedAt = Date()
        tracks[index] = track
        if shouldPersist {
            persistSnapshot()
            recomputeDuplicateIssues()
            bannerMessage = "アートワークを更新しました。"
        }
    }

    func restoreLatestBackup(for trackID: UUID) async {
        guard let index = tracks.firstIndex(where: { $0.id == trackID }) else {
            lastError = LibraryError.trackNotFound.localizedDescription
            return
        }
        do {
            let restoredTrack = try restoreLatestBackupInternal(for: tracks[index])
            tracks[index] = restoredTrack
            persistSnapshot()
            recomputeDuplicateIssues()
            bannerMessage = "最新バックアップを復元しました。"
        } catch {
            lastError = error.localizedDescription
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

    private func saveArtworkData(_ data: Data, name: String) throws -> String {
        let fileName = "\(name).jpg"
        let artURL = artworkDirectory.appendingPathComponent(fileName)
        try data.write(to: artURL, options: .atomic)
        return "Artwork/\(fileName)"
    }

    private func restoreLatestBackupInternal(for track: MusicTrack) throws -> MusicTrack {
        guard let backupURL = backupService.latestBackup(for: track, backupDirectory: backupDirectory) else {
            throw LibraryError.backupNotFound
        }
        let liveURL = rootURL.appendingPathComponent(track.relativeAudioPath)
        if fileManager.fileExists(atPath: liveURL.path) {
            try fileManager.removeItem(at: liveURL)
        }
        try fileManager.copyItem(at: backupURL, to: liveURL)
        let restoredMetadata = try metadataReader.read(from: liveURL, format: track.format, fallbackTitle: track.fileStem)
        var restoredTrack = track
        restoredTrack.tags = restoredMetadata.tags.normalized()
        if let art = restoredMetadata.artworkData {
            restoredTrack.relativeArtworkPath = try saveArtworkData(try artworkNormalizer.normalizedJPEGData(from: art), name: track.id.uuidString)
        } else {
            restoredTrack.relativeArtworkPath = nil
        }
        restoredTrack.editedAt = Date()
        return restoredTrack
    }

    private func loadSnapshot() {
        guard fileManager.fileExists(atPath: snapshotURL.path),
              let data = try? Data(contentsOf: snapshotURL),
              let snapshot = try? JSONDecoder.pretty.decode(LibrarySnapshot.self, from: data)
        else {
            tracks = []
            duplicateIssues = []
            return
        }
        tracks = snapshot.tracks
        recomputeDuplicateIssues()
    }

    private func persistSnapshot() {
        let snapshot = LibrarySnapshot(tracks: tracks)
        guard let data = try? JSONEncoder.pretty.encode(snapshot) else { return }
        try? data.write(to: snapshotURL, options: .atomic)
    }

    private func recomputeDuplicateIssues() {
        let albums = albumSummaries
        var issues: [NearDuplicateIssue] = []
        for lhsIndex in albums.indices {
            for rhsIndex in albums.index(after: lhsIndex)..<albums.endIndex {
                let lhs = albums[lhsIndex]
                let rhs = albums[rhsIndex]
                guard lhs.artist.foldedForMatching == rhs.artist.foldedForMatching else { continue }
                let left = lhs.title.foldedForMatching
                let right = rhs.title.foldedForMatching
                if left == right { continue }
                let overlap = commonPrefixLength(left, right)
                let minimum = min(left.count, right.count)
                if overlap >= max(5, minimum - 2) {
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

    private func commonPrefixLength(_ lhs: String, _ rhs: String) -> Int {
        zip(lhs, rhs).prefix { $0 == $1 }.count
    }
}

struct AudioMetadataReader {
    func read(from url: URL, format: AudioFormat, fallbackTitle: String) throws -> ImportedMetadata {
        switch format {
        case .mp3:
            return try readMP3(from: url, fallbackTitle: fallbackTitle)
        case .m4a:
            return try readM4A(from: url, fallbackTitle: fallbackTitle)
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
}

struct AudioTagWriter {
    func write(tags: TrackTagSnapshot, artworkData: Data?, to url: URL, format: AudioFormat) throws {
        switch format {
        case .mp3:
            try writeMP3(tags: tags, artworkData: artworkData, to: url)
        case .m4a:
            try writeM4A(tags: tags, artworkData: artworkData, to: url)
        }
    }

    private func writeMP3(tags: TrackTagSnapshot, artworkData: Data?, to url: URL) throws {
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

        let tag = builder.build()
        try ID3TagEditor().write(tag: tag, to: url.path)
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
}

struct ArtworkNormalizationService {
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

struct BackupService {
    private func timestampString() -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: .now)
    }

    func snapshot(for track: MusicTrack, libraryRoot: URL, backupDirectory: URL) throws {
        let liveURL = libraryRoot.appendingPathComponent(track.relativeAudioPath)
        guard FileManager.default.fileExists(atPath: liveURL.path) else { return }
        let trackBackupDirectory = backupDirectory.appendingPathComponent(track.id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: trackBackupDirectory, withIntermediateDirectories: true)
        let fileName = "\(timestampString()).\(track.format.fileExtension)"
        let targetURL = trackBackupDirectory.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: targetURL.path) {
            try FileManager.default.removeItem(at: targetURL)
        }
        try FileManager.default.copyItem(at: liveURL, to: targetURL)
    }

    func latestBackup(for track: MusicTrack, backupDirectory: URL) -> URL? {
        let trackBackupDirectory = backupDirectory.appendingPathComponent(track.id.uuidString, isDirectory: true)
        guard let items = try? FileManager.default.contentsOfDirectory(at: trackBackupDirectory, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])
        else {
            return nil
        }
        return items.sorted { lhs, rhs in
            let lhsDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rhsDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lhsDate > rhsDate
        }.first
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
