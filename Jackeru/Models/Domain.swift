import Foundation

enum AudioFormat: String, Codable, CaseIterable, Sendable {
    case mp3
    case m4a
    case flac
    case wav

    init?(fileExtension: String) {
        switch fileExtension.lowercased() {
        case "mp3":
            self = .mp3
        case "m4a", "mp4":
            self = .m4a
        case "flac":
            self = .flac
        case "wav", "wave":
            self = .wav
        default:
            return nil
        }
    }

    var fileExtension: String { rawValue }
}

struct TrackTagSnapshot: Codable, Hashable, Sendable {
    var title: String
    var artist: String
    var albumTitle: String
    var albumArtist: String
    var trackNumber: Int?
    var discNumber: Int?
    var year: Int?
    var genre: String
    var comment: String

    static let empty = TrackTagSnapshot(
        title: "",
        artist: "",
        albumTitle: "",
        albumArtist: "",
        trackNumber: nil,
        discNumber: nil,
        year: nil,
        genre: "",
        comment: ""
    )

    func normalized() -> TrackTagSnapshot {
        TrackTagSnapshot(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            artist: artist.trimmingCharacters(in: .whitespacesAndNewlines),
            albumTitle: albumTitle.trimmingCharacters(in: .whitespacesAndNewlines),
            albumArtist: albumArtist.trimmingCharacters(in: .whitespacesAndNewlines),
            trackNumber: trackNumber.flatMap { $0 > 0 ? $0 : nil },
            discNumber: discNumber.flatMap { $0 > 0 ? $0 : nil },
            year: year.flatMap { (1900...2100).contains($0) ? $0 : nil },
            genre: genre.trimmingCharacters(in: .whitespacesAndNewlines),
            comment: comment.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

struct MusicTrack: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var originalFileName: String
    var relativeAudioPath: String
    var relativeArtworkPath: String?
    var format: AudioFormat
    var tags: TrackTagSnapshot
    var importedAt: Date
    var editedAt: Date

    var albumGroupingKey: String {
        let artistSeed = tags.albumArtist.nonEmpty ?? tags.artist.nonEmpty ?? "unknown-artist"
        let albumSeed = tags.albumTitle.nonEmpty ?? originalFileName.deletingPathExtension
        return "\(artistSeed.foldedForMatching)|\(albumSeed.foldedForMatching)"
    }

    var fileStem: String {
        originalFileName.deletingPathExtension
    }

    func updated(tags: TrackTagSnapshot, artworkPath: String?, editedAt: Date) -> MusicTrack {
        var copy = self
        copy.tags = tags
        copy.relativeArtworkPath = artworkPath
        copy.editedAt = editedAt
        return copy
    }
}

enum AlbumIssue: String, Codable, Hashable, CaseIterable, Identifiable, Sendable {
    case missingArtwork = "Artwork Missing"
    case mixedArtwork = "Artwork Mixed"
    case missingTrackNumbers = "Track Numbers Missing"
    case trackNumberGap = "Track Number Gap"
    case duplicateTrackNumbers = "Duplicate Track Numbers"
    case inconsistentDiscNumbers = "Disc Numbers Inconsistent"
    case inconsistentAlbumArtist = "Album Artist Mismatch"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .missingArtwork:
            return "アートワーク未設定"
        case .mixedArtwork:
            return "アートワーク混在"
        case .missingTrackNumbers:
            return "曲番号未設定"
        case .trackNumberGap:
            return "曲番号欠番"
        case .duplicateTrackNumbers:
            return "曲番号重複"
        case .inconsistentDiscNumbers:
            return "Disc 不整合"
        case .inconsistentAlbumArtist:
            return "Album Artist 不一致"
        }
    }
}

struct AlbumSummary: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let artist: String
    let artworkPath: String?
    let tracks: [MusicTrack]
    let issues: [AlbumIssue]
    let completionRate: Double
    let importedAt: Date
    let editedAt: Date

    var isComplete: Bool {
        completionRate >= 1.0 && issues.isEmpty
    }

    var missingArtworkCount: Int {
        tracks.filter { $0.relativeArtworkPath == nil }.count
    }

    var totalTracks: Int {
        tracks.count
    }

    static func build(from tracks: [MusicTrack]) -> [AlbumSummary] {
        Dictionary(grouping: tracks, by: \.albumGroupingKey)
            .values
            .map(Self.make(for:))
            .sorted { lhs, rhs in
                lhs.importedAt > rhs.importedAt
            }
    }

    static func make(for tracks: [MusicTrack]) -> AlbumSummary {
        let sortedTracks = tracks.sorted {
            ($0.tags.discNumber ?? 0, $0.tags.trackNumber ?? 0, $0.originalFileName) <
            ($1.tags.discNumber ?? 0, $1.tags.trackNumber ?? 0, $1.originalFileName)
        }
        let first = sortedTracks.first!
        let title = first.tags.albumTitle.nonEmpty ?? first.fileStem
        let artist = first.tags.albumArtist.nonEmpty ?? first.tags.artist.nonEmpty ?? "Unknown Artist"
        let artworkCount = sortedTracks.filter { $0.relativeArtworkPath != nil }.count
        let completionRate = sortedTracks.isEmpty ? 0 : Double(artworkCount) / Double(sortedTracks.count)
        let albumArtists = Set(sortedTracks.map { ($0.tags.albumArtist.nonEmpty ?? "").foldedForMatching }.filter { !$0.isEmpty })
        let discNumbers = sortedTracks.compactMap(\.tags.discNumber)
        let positiveDiscNumbers = Set(discNumbers.filter { $0 > 0 })
        let hasMixedDiscPresence = sortedTracks.contains { $0.tags.discNumber == nil } && !discNumbers.isEmpty
        let missingTrackNumbers = sortedTracks.contains { $0.tags.trackNumber == nil }
        let trackSequence = evaluateTrackSequenceIssues(for: sortedTracks)
        var issues: [AlbumIssue] = []
        if artworkCount == 0 {
            issues.append(.missingArtwork)
        } else if artworkCount < sortedTracks.count {
            issues.append(.mixedArtwork)
        }
        if missingTrackNumbers {
            issues.append(.missingTrackNumbers)
        }
        if trackSequence.hasGap {
            issues.append(.trackNumberGap)
        }
        if trackSequence.hasDuplicate {
            issues.append(.duplicateTrackNumbers)
        }
        if hasMixedDiscPresence || discNumbersAreInconsistent(positiveDiscNumbers) {
            issues.append(.inconsistentDiscNumbers)
        }
        if albumArtists.count > 1 {
            issues.append(.inconsistentAlbumArtist)
        }
        return AlbumSummary(
            id: first.albumGroupingKey,
            title: title,
            artist: artist,
            artworkPath: sortedTracks.compactMap(\.relativeArtworkPath).first,
            tracks: sortedTracks,
            issues: issues,
            completionRate: completionRate,
            importedAt: sortedTracks.map(\.importedAt).max() ?? .distantPast,
            editedAt: sortedTracks.map(\.editedAt).max() ?? .distantPast
        )
    }

    private static func discNumbersAreInconsistent(_ discNumbers: Set<Int>) -> Bool {
        guard let highestDiscNumber = discNumbers.max(), !discNumbers.isEmpty else {
            return false
        }
        return discNumbers != Set(1...highestDiscNumber)
    }

    private static func evaluateTrackSequenceIssues(for tracks: [MusicTrack]) -> (hasGap: Bool, hasDuplicate: Bool) {
        let tracksByDisc = Dictionary(grouping: tracks, by: { $0.tags.discNumber ?? 1 })
        var hasGap = false
        var hasDuplicate = false

        for discTracks in tracksByDisc.values {
            let numbers = discTracks.compactMap(\.tags.trackNumber).filter { $0 > 0 }
            guard !numbers.isEmpty else { continue }

            if Set(numbers).count != numbers.count {
                hasDuplicate = true
            }

            if let highest = numbers.max() {
                let expected = Set(1...highest)
                let actual = Set(numbers)
                if actual != expected {
                    hasGap = true
                }
            }
        }

        return (hasGap, hasDuplicate)
    }
}

struct NearDuplicateIssue: Identifiable, Hashable, Sendable {
    let id: String
    let leftAlbumID: String
    let rightAlbumID: String
    let message: String
}

struct LibrarySnapshot: Codable, Sendable {
    var tracks: [MusicTrack]
}

enum ShelfFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case completed = "Completed"
    case incomplete = "Incomplete"
    case recent = "Recent"

    var id: String { rawValue }
}

struct TrackEditorDraft: Equatable, Sendable {
    var tags: TrackTagSnapshot
    var artworkData: Data?
    var applyArtworkToAlbum: Bool
}

struct BatchEditDraft: Equatable, Sendable {
    var albumArtist: String = ""
    var genre: String = ""
    var year: Int?
    var comment: String = ""

    var hasChanges: Bool {
        !albumArtist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !genre.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || year != nil
            || !comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }

    var deletingPathExtension: String {
        (self as NSString).deletingPathExtension
    }

    var foldedForMatching: String {
        folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .joined()
    }
}
