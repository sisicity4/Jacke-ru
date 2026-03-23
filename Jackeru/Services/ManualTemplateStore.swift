import Foundation

@MainActor
final class ManualTemplateStore: ObservableObject {
    @Published private(set) var curatedNineAlbumIDs: [String] = []
    @Published private(set) var curatedFortyTwoAlbumIDs: [String] = []

    private let defaults: UserDefaults
    private let snapshotKey = "manual.templates.snapshot"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        restore()
    }

    func setSelections(_ albumIDs: [String], for kind: CollectionTemplateKind) {
        switch kind {
        case .curatedNine:
            curatedNineAlbumIDs = Array(albumIDs.prefix(kind.selectionLimit ?? albumIDs.count))
        case .curatedFortyTwo:
            curatedFortyTwoAlbumIDs = Array(albumIDs.prefix(kind.selectionLimit ?? albumIDs.count))
        default:
            return
        }
        persist()
    }

    func selection(for kind: CollectionTemplateKind) -> [String] {
        switch kind {
        case .curatedNine:
            return curatedNineAlbumIDs
        case .curatedFortyTwo:
            return curatedFortyTwoAlbumIDs
        default:
            return []
        }
    }

    func templates(from albums: [AlbumSummary]) -> [CollectionTemplate] {
        let albumMap = Dictionary(uniqueKeysWithValues: albums.map { ($0.id, $0) })
        let curatedNine = curatedNineAlbumIDs.compactMap { albumMap[$0] }
        let curatedFortyTwo = curatedFortyTwoAlbumIDs.compactMap { albumMap[$0] }

        return [
            CollectionTemplate(kind: .curatedNine, albums: curatedNine),
            CollectionTemplate(kind: .curatedFortyTwo, albums: curatedFortyTwo)
        ]
    }

    private func persist() {
        let snapshot = Snapshot(curatedNineAlbumIDs: curatedNineAlbumIDs, curatedFortyTwoAlbumIDs: curatedFortyTwoAlbumIDs)
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: snapshotKey)
        }
    }

    private func restore() {
        guard let data = defaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return
        }
        curatedNineAlbumIDs = snapshot.curatedNineAlbumIDs
        curatedFortyTwoAlbumIDs = snapshot.curatedFortyTwoAlbumIDs
    }
}

private struct Snapshot: Codable {
    var curatedNineAlbumIDs: [String]
    var curatedFortyTwoAlbumIDs: [String]
}
