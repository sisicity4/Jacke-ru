# Implementation Status

## Implemented
- New SwiftUI iPhone app scaffold
- Home / Shelf / Artwork Inbox / Album Detail / Track Editor
- Local JSON persistence
- App-managed audio/artwork/backups directories
- Files import for `mp3` / `m4a`
- Metadata reading for `mp3` / `m4a`
- Metadata writing for supported fields
- Artwork normalization to square JPEG
- Album-wide artwork apply
- Transactional import / save / album artwork apply with rollback on failure
- Completion metrics for artwork coverage
- Recent additions / recent edits / complete / incomplete sections
- Latest-backup restore flow
- Backup retention cap

## Partially implemented
- 表記ゆれ検出
  - MVP では album artist と title の近似候補だけ検出
  - より高度な fuzzy matching は未着手

## Deferred
- `flac` support
- Share image rendering
- Collection template output
- ShazamKit assist
- Multi-step undo history
- Batch tag editing across multiple albums
