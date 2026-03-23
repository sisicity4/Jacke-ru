import Foundation

enum CollectionTemplateKind: String, CaseIterable, Identifiable, Sendable {
    case recentAdditions
    case completedAlbums
    case curatedNine
    case curatedFortyTwo

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recentAdditions:
            return "最近追加した盤"
        case .completedAlbums:
            return "完成した盤"
        case .curatedNine:
            return "私を構成する 9 枚"
        case .curatedFortyTwo:
            return "私を構成する 42 枚"
        }
    }

    var subtitle: String {
        switch self {
        case .recentAdditions:
            return "最近ライブラリに迎えた作品を静かに並べる"
        case .completedAlbums:
            return "整え終わったアルバムだけを抜き出して見せる"
        case .curatedNine:
            return "自分の核になる 9 枚を手で選んで並べる"
        case .curatedFortyTwo:
            return "長く効いている 42 枚を棚から選び出して並べる"
        }
    }

    var selectionLimit: Int? {
        switch self {
        case .curatedNine:
            return 9
        case .curatedFortyTwo:
            return 42
        default:
            return nil
        }
    }
}

struct CollectionTemplate: Identifiable, Sendable {
    let kind: CollectionTemplateKind
    let albums: [AlbumSummary]

    var id: CollectionTemplateKind { kind }
    var title: String { kind.title }
    var subtitle: String { kind.subtitle }

    static func build(from albums: [AlbumSummary]) -> [CollectionTemplate] {
        let recent = Array(albums.sorted(by: { $0.importedAt > $1.importedAt }).prefix(9))
        let completed = Array(albums.filter(\.isComplete).sorted(by: { $0.editedAt > $1.editedAt }).prefix(9))

        return [
            CollectionTemplate(kind: .recentAdditions, albums: recent),
            CollectionTemplate(kind: .completedAlbums, albums: completed)
        ].filter { !$0.albums.isEmpty }
    }
}
