# ジャケる

「自分で持っている音楽を、整えて、集めて、愛でるためのアプリ」。

`ジャケる` は、`mp3` / `m4a` / `flac` / `wav` のようなローカル音源を Files から読み込み、タグとアートワークを整え、アルバム単位で静かに眺められる iPhone 向け SwiftUI アプリです。ストリーミング再生ではなく、所有している作品を気持ちよく保つことを主目的にしています。

## Current MVP
- Files アプリ経由のローカル音源 import
- `mp3` / `m4a` / `flac` / `wav` のメタデータ読込
- 曲名 / アーティスト / アルバム / Album Artist / Track / Disc / 年 / Genre / コメント / アートワーク編集
- 正方形 JPEG のアートワーク正規化と埋め込み
- 同一アルバムへのアートワーク一括適用
- アートワーク未設定アルバムの一覧化と完成率表示
- 最近追加 / 最近編集 / 完成 / 未完成 のコレクション表示
- `最近追加した盤` / `完成した盤` / `私を構成する 9 枚` / `私を構成する 42 枚` のテンプレート共有
- 保存前バックアップと複数世代バックアップ復元
- Album 単位のバッチ編集
- ShazamKit による補助認識
- バックグラウンド再生 / ロック画面操作 / queue 永続化

## Tooling
- Xcode 26.3
- Swift 6.2
- XcodeGen
- Swift Packages:
  - `ID3TagEditor` for `mp3`
  - `SwiftTaggerMP4` for `m4a`
  - `SFBAudioEngine` for `flac` / `wav`

## Quick Start
```bash
xcodegen generate
open Jackeru.xcodeproj
```

CLI build:
```bash
xcodebuild -project Jackeru.xcodeproj -scheme Jackeru -destination 'platform=iOS Simulator,name=iPhone 16' build
```

## Docs
- [product-plan.md](docs/product-plan.md)
- [status.md](docs/status.md)
- [research.md](docs/research.md)
- [competitive-analysis-ja.md](docs/competitive-analysis-ja.md)
- [playback-wireframes-ja.md](docs/playback-wireframes-ja.md)
- [ui-improvement-tasks-ja.md](docs/ui-improvement-tasks-ja.md)
- [unimplemented-tasks-ja.md](docs/unimplemented-tasks-ja.md)
- [iphone-device-test-checklist-ja.md](docs/iphone-device-test-checklist-ja.md)
- [retrospective.md](docs/retrospective.md)
