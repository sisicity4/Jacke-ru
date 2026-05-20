import SwiftUI

struct BatchEditView: View {
    @EnvironmentObject private var store: LibraryStore
    @Environment(\.dismiss) private var dismiss

    let albumID: String

    @State private var draft = BatchEditDraft()

    var body: some View {
        NavigationStack {
            Form {
                Section("まとめて上書きする項目") {
                    TextField("Album Artist", text: $draft.albumArtist)
                    TextField("Genre", text: $draft.genre)
                    TextField("Year", value: $draft.year, format: .number)
                        .keyboardType(.numberPad)
                    TextField("Comment", text: $draft.comment, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section("注意") {
                    Text("空欄の項目は変更しません。入力した項目だけを、このアルバム内の全曲へ適用します。")
                        .font(.caption)
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(StudioBackground())
            .navigationTitle("バッチ編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("閉じる") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("適用") {
                        Task {
                            let didApply = await store.applyBatchEdits(albumID: albumID, draft: draft)
                            if didApply {
                                dismiss()
                            }
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(!draft.hasChanges)
                }
            }
        }
    }
}
