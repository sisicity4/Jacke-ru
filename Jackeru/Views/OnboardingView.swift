import SwiftUI

struct OnboardingView: View {
    let startImport: () -> Void
    let finish: () -> Void

    @State private var selection = 0

    private let pages: [OnboardingPage] = [
        .init(
            title: "手元の音楽を入れる",
            subtitle: "まずは Files から数曲だけ。プレイヤーではなく、棚の入口です。",
            accent: "取り込む"
        ),
        .init(
            title: "抜けを見つけて整える",
            subtitle: "アートワークやタグの未完成を見つけて、アルバム単位で揃えます。",
            accent: "整える"
        ),
        .init(
            title: "完成した作品を並べる",
            subtitle: "仕上がったアルバムが静かに増えていく。その感覚を主役にします。",
            accent: "並べる"
        )
    ]

    var body: some View {
        ZStack {
            StudioBackground()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("あとで") {
                        finish()
                    }
                    .foregroundStyle(.white.opacity(0.72))
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)

                TabView(selection: $selection) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                        VStack(spacing: 24) {
                            page.preview
                                .frame(height: 320)

                            VStack(spacing: 12) {
                                Text(page.accent)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.58))
                                    .tracking(1.8)
                                Text(page.title)
                                    .font(.system(.largeTitle, design: .serif, weight: .bold))
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(.white)
                                Text(page.subtitle)
                                    .font(.body)
                                    .foregroundStyle(.white.opacity(0.7))
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 12)
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 30)
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                VStack(spacing: 18) {
                    HStack(spacing: 8) {
                        ForEach(pages.indices, id: \.self) { index in
                            Capsule()
                                .fill(index == selection ? Color.white : Color.white.opacity(0.18))
                                .frame(width: index == selection ? 26 : 8, height: 8)
                        }
                    }

                    if selection == pages.indices.last {
                        VStack(spacing: 10) {
                            Button(action: startImport) {
                                Text("Files から始める")
                                    .font(.headline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .background(Color.white, in: Capsule())
                                    .foregroundStyle(.black)
                            }

                            Button(action: finish) {
                                Text("ライブラリを見る")
                                    .font(.subheadline.weight(.medium))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(Color.white.opacity(0.08), in: Capsule())
                                    .foregroundStyle(.white)
                            }
                        }
                    } else {
                        Button {
                            withAnimation(.smooth(duration: 0.28)) {
                                selection += 1
                            }
                        } label: {
                            Text("次へ")
                                .font(.headline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(Color.white.opacity(0.12), in: Capsule())
                                .foregroundStyle(.white)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 34)
                .padding(.top, 12)
            }
        }
        .interactiveDismissDisabled()
    }
}

private struct OnboardingPage {
    let title: String
    let subtitle: String
    let accent: String

    @ViewBuilder
    var preview: some View {
        switch accent {
        case "取り込む":
            OnboardingImportPreview()
        case "整える":
            OnboardingArtworkPreview()
        default:
            OnboardingShelfPreview()
        }
    }
}

private struct OnboardingImportPreview: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(Color.white.opacity(0.04))

            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    previewCard(symbol: "music.note.list", title: "mp3")
                        .offset(y: animate ? -8 : 8)
                    previewCard(symbol: "waveform", title: "flac")
                        .offset(y: animate ? 8 : -8)
                    previewCard(symbol: "recordingtape", title: "wav")
                        .offset(y: animate ? -4 : 10)
                }

                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.white.opacity(0.78))
                    .scaleEffect(animate ? 1.06 : 0.92)

                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .frame(height: 88)
                    .overlay(alignment: .leading) {
                        HStack(spacing: 14) {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.white.opacity(0.1))
                                .frame(width: 56, height: 56)
                                .overlay {
                                    Image(systemName: "opticaldisc.fill")
                                        .foregroundStyle(.white.opacity(0.74))
                                }
                            VStack(alignment: .leading, spacing: 8) {
                                Capsule()
                                    .fill(Color.white.opacity(0.84))
                                    .frame(width: animate ? 150 : 110, height: 10)
                                Capsule()
                                    .fill(Color.white.opacity(0.24))
                                    .frame(width: 110, height: 8)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 18)
                    }
                    .padding(.horizontal, 18)
            }
            .padding(24)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }

    private func previewCard(symbol: String, title: String) -> some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(.ultraThinMaterial)
            .frame(width: 82, height: 110)
            .overlay {
                VStack(spacing: 10) {
                    Image(systemName: symbol)
                        .font(.title3)
                    Text(title)
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(.white)
            }
    }
}

private struct OnboardingArtworkPreview: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(Color.white.opacity(0.04))

            VStack(spacing: 20) {
                HStack(spacing: 14) {
                    artworkCard(filled: true, delayOffset: animate ? -8 : 0)
                    artworkCard(filled: animate, delayOffset: animate ? 8 : -2)
                    artworkCard(filled: true, delayOffset: animate ? -4 : 4)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Artwork")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.68))
                        Spacer()
                        Text(animate ? "100%" : "67%")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(Color.white.opacity(0.86))
                                .frame(width: proxy.size.width * (animate ? 1.0 : 0.67))
                        }
                    }
                    .frame(height: 9)
                }
                .padding(.horizontal, 26)

                HStack(spacing: 10) {
                    Label("未設定を検出", systemImage: "sparkles.rectangle.stack")
                    Label("一括で反映", systemImage: "square.stack.3d.up.fill")
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.8))
            }
            .padding(24)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }

    private func artworkCard(filled: Bool, delayOffset: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(.ultraThinMaterial)
            .frame(width: 84, height: 112)
            .overlay {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(filled ? Color.white.opacity(0.18) : Color.white.opacity(0.04))
                        .padding(12)
                    if filled {
                        Image(systemName: "photo.fill")
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.85))
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "photo")
                                .font(.title3)
                            Text("NO ART")
                                .font(.caption2.weight(.semibold))
                        }
                        .foregroundStyle(.white.opacity(0.58))
                    }
                }
            }
            .offset(y: delayOffset)
    }
}

private struct OnboardingShelfPreview: View {
    @State private var animate = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(Color.white.opacity(0.04))

            VStack(spacing: 20) {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(0..<6, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.white.opacity(index.isMultiple(of: 2) ? 0.16 : 0.1))
                            .frame(height: 88)
                            .overlay(alignment: .bottomLeading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.2))
                                    .frame(width: animate ? 36 : 22, height: 6)
                                    .padding(10)
                            }
                            .scaleEffect(animate && index == 1 ? 1.05 : 1.0)
                            .offset(y: animate && index >= 3 ? -3 : 0)
                    }
                }
                .padding(.horizontal, 22)

                HStack(spacing: 10) {
                    Label("完成", systemImage: "checkmark.circle.fill")
                    Label("未完成", systemImage: "circle.dotted.circle")
                    Label("最近追加", systemImage: "clock.fill")
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.78))
            }
            .padding(24)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.9).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }
}
