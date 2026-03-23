import SwiftUI
import UIKit

struct CollectionTemplateCard: View {
    let template: CollectionTemplate
    let rootURL: URL
    let openTemplate: () -> Void

    var body: some View {
        Button(action: openTemplate) {
            GlassPanel {
                VStack(alignment: .leading, spacing: 14) {
                    templatePreviewGrid
                    VStack(alignment: .leading, spacing: 6) {
                        Text(template.title)
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text(template.subtitle)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.62))
                            .lineLimit(2)
                    }
                }
            }
        }
        .buttonStyle(.plain)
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
                .fill(Color.white.opacity(0.08))
                .overlay {
                    Image(systemName: "opticaldisc.fill")
                        .foregroundStyle(.white.opacity(0.72))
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
                                    .foregroundStyle(.white)
                                Text("ジャケット一覧を主役にした、静かな共有画像を書き出します。")
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.65))

                                if let exportURL {
                                    ShareLink(item: exportURL) {
                                        Label("画像を書き出す", systemImage: "square.and.arrow.up")
                                            .font(.subheadline.weight(.semibold))
                                            .frame(maxWidth: .infinity)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 12)
                                            .background(Color.white, in: Capsule())
                                            .foregroundStyle(.black)
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    ProgressView()
                                        .tint(.white)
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

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("ジャケる")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.58))
                Text(template.title)
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                Text("\(template.albums.count) 枚")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.68))
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(template.albums.prefix(9), id: \.id) { album in
                    posterArtwork(for: album.artworkPath.map { rootURL.appendingPathComponent($0) })
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.09, green: 0.09, blue: 0.10),
                    Color(red: 0.04, green: 0.04, blue: 0.05),
                    Color.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 32, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.28), radius: 18, x: 0, y: 10)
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
                .fill(Color.white.opacity(0.08))
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    Image(systemName: "opticaldisc.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(.white.opacity(0.72))
                }
        }
    }
}
