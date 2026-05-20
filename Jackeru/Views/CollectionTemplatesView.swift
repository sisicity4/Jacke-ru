import SwiftUI
import UIKit

struct CollectionTemplateCard: View {
    let template: CollectionTemplate
    let rootURL: URL
    let openTemplate: () -> Void
    var editTemplate: (() -> Void)?

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: openTemplate) {
                    VStack(alignment: .leading, spacing: 14) {
                        templatePreviewGrid
                        VStack(alignment: .leading, spacing: 6) {
                            Text(template.title)
                                .font(.headline)
                                .foregroundStyle(AppPalette.textPrimary)
                            Text(template.subtitle)
                                .font(.caption)
                                .foregroundStyle(AppPalette.textSecondary)
                                .lineLimit(2)
                        }
                    }
                }
                .buttonStyle(.plain)

                if let editTemplate {
                    Button(action: editTemplate) {
                        Label(template.albums.isEmpty ? "作品を選ぶ" : "選び直す", systemImage: "slider.horizontal.3")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(AppPalette.muted, in: Capsule())
                            .foregroundStyle(AppPalette.textPrimary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var templatePreviewGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
            ForEach(template.albums.prefix(9), id: \.id) { album in
                templateArtwork(for: album.artworkPath.map { rootURL.appendingPathComponent($0) })
                    .aspectRatio(1, contentMode: .fit)
            }
        }
    }

    @ViewBuilder
    private func templateArtwork(for url: URL?) -> some View {
        if let url, let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(1, contentMode: .fill)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppPalette.controlBackground)
                .overlay {
                    Image(systemName: "opticaldisc.fill")
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(AppPalette.border, lineWidth: 1)
                }
        }
    }
}

struct CollectionTemplateSheet: View {
    let template: CollectionTemplate
    let rootURL: URL

    @Environment(\.dismiss) private var dismiss
    @State private var exportURL: URL?

    var body: some View {
        NavigationStack {
            ZStack {
                StudioBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        CollectionTemplatePoster(template: template, rootURL: rootURL)
                            .padding(.top, 12)

                        GlassPanel {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(template.title)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                Text("共有用の画像を書き出します。")
                                    .font(.subheadline)
                                    .foregroundStyle(AppPalette.textSecondary)

                                if let exportURL {
                                    ShareLink(item: exportURL) {
                                        Label("画像を書き出す", systemImage: "square.and.arrow.up")
                                            .font(.subheadline.weight(.semibold))
                                            .frame(maxWidth: .infinity)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 12)
                                            .background(AppPalette.accent, in: Capsule())
                                            .foregroundStyle(AppPalette.onAccent)
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    if template.albums.isEmpty {
                                        Text("先にこのテンプレートへ作品を選ぶと、ここに共有画像が出ます。")
                                            .font(.subheadline)
                                            .foregroundStyle(AppPalette.textSecondary)
                                    } else {
                                        ProgressView()
                                            .tint(AppPalette.textPrimary)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                }
            }
            .navigationTitle("テンプレート")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("閉じる") {
                        dismiss()
                    }
                }
            }
        }
        .task {
            if exportURL == nil {
                exportURL = renderTemplateImage(template: template, rootURL: rootURL)
            }
        }
    }

    private func renderTemplateImage(template: CollectionTemplate, rootURL: URL) -> URL? {
        let renderer = ImageRenderer(content: CollectionTemplatePoster(template: template, rootURL: rootURL))
        renderer.scale = UIScreen.main.scale

        guard let image = renderer.uiImage, let data = image.pngData() else {
            return nil
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("jackeru-template-\(template.kind.rawValue)-\(UUID().uuidString).png")
        try? data.write(to: url, options: .atomic)
        return url
    }
}

struct CollectionTemplatePoster: View {
    let template: CollectionTemplate
    let rootURL: URL

    private var columns: [GridItem] {
        let count = template.kind == .curatedFortyTwo ? 6 : 3
        return Array(repeating: GridItem(.flexible(), spacing: 10), count: count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("ジャケる")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.textSecondary)
                Text(template.title)
                    .font(.system(size: 28, weight: .bold, design: .default))
                    .foregroundStyle(AppPalette.textPrimary)
                Text("\(template.albums.count) 枚")
                    .font(.subheadline)
                    .foregroundStyle(AppPalette.textSecondary)
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(template.albums.prefix(template.kind.selectionLimit ?? 9), id: \.id) { album in
                    posterArtwork(for: album.artworkPath.map { rootURL.appendingPathComponent($0) })
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.controlBackground, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .stroke(AppPalette.border, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: 4)
    }

    @ViewBuilder
    private func posterArtwork(for url: URL?) -> some View {
        if let url, let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(1, contentMode: .fill)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(AppPalette.muted)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    Image(systemName: "opticaldisc.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(AppPalette.textSecondary)
                }
        }
    }
}

struct TemplateSelectionSheet: View {
    let kind: CollectionTemplateKind
    let albums: [AlbumSummary]

    @EnvironmentObject private var manualTemplates: ManualTemplateStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedIDs: Set<String> = []

    var body: some View {
        NavigationStack {
            List(albums, id: \.id) { album in
                Button {
                    toggle(albumID: album.id)
                } label: {
                    HStack(spacing: 12) {
                        selectionIndicator(album.id)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(album.title)
                                .foregroundStyle(AppPalette.textPrimary)
                            Text(album.artist)
                                .font(.caption)
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background(StudioBackground())
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("閉じる") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        manualTemplates.setSelections(Array(selectedIDs), for: kind)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .safeAreaInset(edge: .top) {
                GlassPanel {
                    HStack {
                        Text("\(selectedIDs.count) / \(kind.selectionLimit ?? 0) 枚")
                            .foregroundStyle(AppPalette.textPrimary)
                        Spacer()
                        Text(kind.subtitle)
                            .font(.caption)
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                }
                .padding(.horizontal, 16)
            }
            .task {
                selectedIDs = Set(manualTemplates.selection(for: kind))
            }
        }
    }

    private func toggle(albumID: String) {
        if selectedIDs.contains(albumID) {
            selectedIDs.remove(albumID)
            return
        }
        let limit = kind.selectionLimit ?? .max
        guard selectedIDs.count < limit else { return }
        selectedIDs.insert(albumID)
    }

    private func selectionIndicator(_ albumID: String) -> some View {
        Circle()
            .fill(selectedIDs.contains(albumID) ? AppPalette.accent : AppPalette.muted)
            .frame(width: 18, height: 18)
            .overlay {
                if selectedIDs.contains(albumID) {
                    Image(systemName: "checkmark")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppPalette.onAccent)
                }
            }
    }
}
