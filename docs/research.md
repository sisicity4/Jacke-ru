# Research Notes

更新日: 2026-03-20

## Apple references
- Apple WWDC22 "What's new in the Photos picker"
  - Link: https://developer.apple.com/videos/play/wwdc2022/10023/
  - Why it matters: PhotosPicker は SwiftUI から扱え、写真ライブラリ権限なしで安全に画像選択できる。Apple は大きいアセットや永続利用が必要な場合、アプリ管理ディレクトリへコピーすることを推奨している。`ジャケる` のアートワーク取込はこの方針に従う。

## Metadata libraries
- ID3TagEditor
  - Link: https://github.com/chicio/ID3TagEditor
  - Notes: `mp3` の ID3 読み書きが可能。iOS ビルドバッジがあり、`title`, `album`, `albumArtist`, `artist`, `trackPosition`, `discPosition`, `recordingYear`, `comment`, `attachedPicture` を扱える。
- SwiftTaggerMP4
  - Link: https://github.com/NCrusher74/SwiftTaggerMP4
  - Notes: `m4a` を含む MP4 audio metadata の読み書きが可能。`title`, `album`, `artist`, `albumArtist`, `customGenre`, `comment`, `trackNumber`, `discNumber`, `recordingDate`, `coverArt` を扱える。
- SFBAudioEngine
  - Link: https://github.com/sbooth/SFBAudioEngine
  - Notes: README と公開ヘッダで properties / metadata の読書き、および `FLAC` と `WAVE` のサポートが明示されている。`ジャケる` では `flac` / `wav` の metadata 読書きに使用する。

## Compatibility decisions
- Artwork normalization target:
  - square
  - JPEG
  - sRGB
  - one embedded image per file
  - max 1600 px
- Metadata scope in MVP:
  - title
  - artist
  - album
  - album artist
  - track number
  - disc number
  - year
  - genre
  - comment
  - artwork
- Files are copied into the app sandbox before mutation to avoid relying on external provider semantics.

## Design direction references
- The UI direction is derived from current iOS material usage patterns rather than full-screen glass. `ジャケる` limits material to controls and cards so the jacket art stays primary.

## Competitive positioning
- 競合比較と差別化の日本語整理は `docs/competitive-analysis-ja.md` を参照。
- このアプリは再生主体アプリではなく、ローカル音源のタグ整備とコレクション完成体験を主軸に置く。
