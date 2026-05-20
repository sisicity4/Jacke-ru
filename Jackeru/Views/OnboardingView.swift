import SwiftUI

struct OnboardingView: View {
    let startImport: () -> Void
    let finish: () -> Void

    var body: some View {
        ZStack {
            StudioBackground()

            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Spacer()
                    Button("あとで") {
                        finish()
                    }
                    .foregroundStyle(AppPalette.textSecondary)
                }

                Spacer()

                VStack(alignment: .leading, spacing: 18) {
                    Text("ジャケる")
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(AppPalette.textPrimary)

                    Text("手元の音楽を整えて管理するためのアプリです。")
                        .font(.body)
                        .foregroundStyle(AppPalette.textSecondary)

                    GlassPanel {
                        VStack(alignment: .leading, spacing: 14) {
                            onboardingRow(title: "できること", body: "音源の取り込み、タグ編集、アートワーク整理、再生確認")
                            Divider()
                            onboardingRow(title: "最初にやること", body: "Files から数曲読み込み、未完成の作品を確認する")
                        }
                    }
                }

                VStack(spacing: 12) {
                    Button(action: startImport) {
                        Text("Files から読み込む")
                            .font(.headline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(AppPalette.accent, in: Capsule())
                            .foregroundStyle(AppPalette.onAccent)
                    }
                    .buttonStyle(.plain)

                    Button(action: finish) {
                        Text("あとで")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppPalette.muted, in: Capsule())
                            .foregroundStyle(AppPalette.textPrimary)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
        }
        .interactiveDismissDisabled()
    }

    private func onboardingRow(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.textSecondary)
            Text(body)
                .font(.subheadline)
                .foregroundStyle(AppPalette.textPrimary)
        }
    }
}
