# Retrospective

## What this iteration optimized for
- Empty repo からすぐ動く iPhone アプリの土台
- 個人開発で保守できる軽さ
- 将来の `flac` や share export を載せやすい責務分離

## Tradeoffs
- 永続化は SwiftData ではなく JSON snapshot を採用
  - 理由: ファイル中心のアプリで、スキーマ進化より移植性と可視性を優先
- UI は MVP として Home / Shelf / Artwork Inbox に集約
  - 理由: 機能を分散させず、タグ編集とコレクションの軸を守るため
- metadata write は対応フィールドに限定
  - 理由: 汎用互換性を保ちながら個人開発の複雑さを抑えるため

## Next iteration
- 共有用テンプレートレンダラ
- `flac` service abstraction
- fuzzy issue detector の改善
- preview and onboarding polish

