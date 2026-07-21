# Implementation Status

## Implemented
- New SwiftUI iPhone app scaffold
- Home / Shelf / Artwork Inbox / Album Detail / Track Editor
- First-launch onboarding
- Mini Player and Now Playing sheet
- Home / Shelf / Artwork Inbox playback shortcuts
- Loop playback toggle
- Background playback
- Lock screen / remote command controls
- Playback queue persistence
- Home のテンプレート共有カード
- `最近追加した盤` / `完成した盤` の画像書き出し
- `私を構成する 9 枚` / `私を構成する 42 枚` の手動選択テンプレート
- Local JSON persistence
- App-managed audio/artwork/backups directories
- Files import for `mp3` / `m4a` / `flac` / `wav`
- Metadata reading for `mp3` / `m4a` / `flac` / `wav`
- Metadata writing for supported fields
- Artwork normalization to square JPEG
- Album-wide artwork apply
- Transactional import / save / album artwork apply with rollback on failure
- Completion metrics for artwork coverage
- Recent additions / recent edits / complete / incomplete sections
- Multi-step backup restore flow
- Backup retention cap
- Local playback for album detail and track preview
- Now Playing から album detail / current track edit への復帰導線
- Album 単位の batch edit
- ShazamKit による補助認識
- 高度な fuzzy matching の強化
- App Icon 設定
- 実機 QA チェックリストと結果ログ雛形

## Partially implemented
- 実機 QA
  - 実機テスト手順、App Icon 確認観点、結果ログ雛形は追加済み
  - iPhone 実機での確認結果蓄積は未着手
- 表記ゆれ検出
  - album artist と title の近似候補、track 番号の欠番、track 番号重複、token / bigram / 距離ベースの近似検出まで対応
  - 作品名の別名辞書やより深い自動修正は未実装
- 再生導線
  - Home / Shelf / Artwork Inbox / Album Detail / Track Editor / Mini Player / Now Playing まで接続済み
  - 15 秒スキップとシャッフル再生は採用しない
  - AirPlay、ReplayGain、波形表示は未実装
- コレクションテンプレート
  - `最近追加した盤` `完成した盤` `私を構成する 9 枚` `私を構成する 42 枚` までは実装済み
  - テンプレート編集の高度な並べ替えや注釈は未実装
- Undo
  - バックアップ一覧から任意世代へ戻せる
  - 編集単位の細粒度 Undo / Redo スタックは未実装
- Batch edit
  - Album 単位で `Album Artist / Genre / Year / Comment` を一括編集できる
  - 複数 album をまたぐ一括修正は未実装

## Deferred
- AirPlay
- ReplayGain
- 波形表示
- 複数 album をまたぐ batch edit
- 編集単位の Undo / Redo スタック
