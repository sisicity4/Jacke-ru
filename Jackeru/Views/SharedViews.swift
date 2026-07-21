import SwiftUI

enum AppPalette {
    static let background = Color(.systemGroupedBackground)
    static let card = Color(.secondarySystemGroupedBackground)
    static let controlBackground = Color(.tertiarySystemGroupedBackground)
    static let border = Color(.separator).opacity(0.45)
    static let textPrimary = Color(.label)
    static let textSecondary = Color(.secondaryLabel)
    static let accent = Color(.label)
    static let onAccent = Color(.systemBackground)
    static let muted = Color(.tertiarySystemFill)
}

struct StudioBackground: View {
    var body: some View {
        AppPalette.background
            .ignoresSafeArea()
    }
}

struct GlassPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(16)
            .background(AppPalette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(AppPalette.border, lineWidth: 1)
            }
    }
}

struct ArtworkTile: View {
    let title: String
    let subtitle: String
    let artworkURL: URL?
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: compact ? 16 : 20, style: .continuous)
                    .fill(AppPalette.controlBackground)

                if let artworkURL, let uiImage = UIImage(contentsOfFile: artworkURL.path) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(1, contentMode: .fill)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "opticaldisc")
                            .font(.system(size: compact ? 22 : 30, weight: .regular))
                            .foregroundStyle(AppPalette.textSecondary)
                        Text("ARTWORK")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                }
            }
            .frame(height: compact ? 132 : 180)
            .clipShape(RoundedRectangle(cornerRadius: compact ? 16 : 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: compact ? 16 : 20, style: .continuous)
                    .stroke(AppPalette.border, lineWidth: 1)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(compact ? .headline : .title3, design: .default, weight: .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(2)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(1)
            }
        }
    }
}

struct MetricCard: View {
    let label: String
    let value: String
    let caption: String

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 8) {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.textSecondary)
                Text(value)
                    .font(.system(.title, design: .default, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct QuickStartStepCard: View {
    let symbol: String
    let title: String
    let caption: String

    var body: some View {
        GlassPanel {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .frame(width: 30, height: 30)
                    .background(AppPalette.muted, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(AppPalette.textSecondary)
                }

                Spacer()
            }
        }
    }
}

struct QuickStartRow: View {
    let index: String
    let title: String
    let caption: String

    var body: some View {
        HStack(spacing: 12) {
            Text(index)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(width: 24, height: 24)
                .background(AppPalette.muted, in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(AppPalette.textSecondary)
            }

            Spacer()
        }
    }
}

struct IssueBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(AppPalette.muted, in: Capsule())
            .foregroundStyle(AppPalette.textSecondary)
    }
}

struct CompletionBar: View {
    let rate: Double
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer()
                Text("\(Int(rate * 100))%")
                    .foregroundStyle(AppPalette.textPrimary)
            }
            .font(.caption.weight(.medium))

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(AppPalette.muted)
                    Capsule()
                        .fill(AppPalette.accent)
                        .frame(width: proxy.size.width * rate)
                }
            }
            .frame(height: 6)
        }
    }
}

struct BannerView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(AppPalette.controlBackground, in: Capsule())
            .overlay {
                Capsule().stroke(AppPalette.border, lineWidth: 1)
            }
            .foregroundStyle(AppPalette.textPrimary)
            .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 4)
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(AppPalette.textPrimary)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.caption)
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
    }
}

struct FlowLayout<Data: RandomAccessCollection, Content: View>: View where Data.Element: Hashable {
    let items: Data
    let content: (Data.Element) -> Content

    init(items: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.items = items
        self.content = content
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), alignment: .leading)], alignment: .leading, spacing: 8) {
            ForEach(Array(items), id: \.self) { item in
                content(item)
            }
        }
    }
}
