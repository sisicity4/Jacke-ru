import XCTest
@testable import Jackeru

final class JackeruTests: XCTestCase {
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
}
