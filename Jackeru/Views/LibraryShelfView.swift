import SwiftUI

struct LibraryShelfView: View {
    @EnvironmentObject private var store: LibraryStore
    @State private var query = ""
    @State private var filter: ShelfFilter = .all

    private let columns = [
        GridItem(.adaptive(minimum: 155), spacing: 18)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Picker("Filter", selection: $filter) {
                    ForEach(ShelfFilter.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(store.filteredAlbums(query: query, filter: filter), id: \.id) { album in
                        NavigationLink {
                            AlbumDetailView(albumID: album.id)
                        } label: {
                            ArtworkTile(
                                title: album.title,
                                subtitle: album.artist,
                                artworkURL: album.artworkPath.map { store.rootURL.appendingPathComponent($0) }
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle("Shelf")
        .searchable(text: $query, prompt: "アルバム / アーティスト / 曲名")
    }
}

