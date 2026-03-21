# Implementation Status

## Implemented
- New SwiftUI iPhone app scaffold
- Home / Shelf / Artwork Inbox / Album Detail / Track Editor
- First-launch onboarding
- Mini Player and Now Playing sheet
- Home / Shelf / Artwork Inbox playback shortcuts
- Loop playback toggle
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
- Latest-backup restore flow
- Backup retention cap
- Local playback for album detail and track preview
- Now Playing から album detail / current track edit への復帰導線

## Partially implemented
- 表記ゆれ検出
  - MVP では album artist と title の近似候補だけ検出
  - より高度な fuzzy matching は未着手
- 再生導線
  - Home / Shelf / Artwork Inbox / Album Detail / Track Editor / Mini Player / Now Playing までは接続済み
  - 15 秒スキップとシャッフル再生は採用しない
  - バックグラウンド再生、ロック画面操作、queue 永続化は未着手

## Deferred
- Share image rendering
- Collection template output
- ShazamKit assist
- Multi-step undo history
- Batch tag editing across multiple albums
