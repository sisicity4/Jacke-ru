# ジャケる Product Plan

## 1. コンセプト整理
`ジャケる` は、ローカル音源を「整える」と「集める」に特化した iPhone アプリです。主語は再生ではなく所有で、配信に乗らない音源や手元の作品にも居場所を作ります。感情的な価値はジャケットとアルバム単位の完成感にあり、UX は「作品を雑に扱わない道具」で統一します。

## 2. MVPで入れるべき機能
- Files 経由の `mp3` / `m4a` / `flac` / `wav` 取り込み
- 主要タグ編集
- アートワーク未設定アルバム検出
- 写真 / Files / クリップボードからのアートワーク設定
- 同アルバム一括適用
- アートワークの正方形 JPEG 正規化
- 棚表示のコレクション一覧
- 最近追加 / 最近編集 / 完成 / 未完成 の可視化
- バックアップと最新バックアップ復元

## 3. 後から追加すべき拡張機能
- 表記ゆれの自動修正提案
- 共有画像レンダリングの高品位化
- 複数 album をまたぐ batch edit
- 編集単位の Undo / Redo 履歴
- AirPlay / ReplayGain / 波形表示

## 4. 画面一覧
- Home: 最初にやること、進捗、最近の変化、最近触った作品の補助再生
- Onboarding: 初回起動時の導入と最初の 3 ステップ案内
- Shelf: アルバム棚、検索、完成度フィルタ、ジャケット単位の補助再生
- Artwork Inbox: ジャケット未設定アルバムの処理キューと確認用再生
- Album Detail: アルバム単位の確認と一括適用
- Track Editor: 1 曲単位のタグ編集、試聴、バックアップ復元
- Mini Player: どの画面にもぶら下がる再生状態表示
- Now Playing Sheet: 再生中トラックの一時的な詳細操作とループ切り替え

## 5. 画面遷移
- Home -> Import
- Home -> Album Detail
- Onboarding -> Home / Import
- Shelf -> Album Detail
- Artwork Inbox -> Album Detail
- Album Detail -> Track Editor
- Album Detail -> Album Playback
- Any Screen -> Mini Player -> Now Playing Sheet
- Track Editor -> Save / Restore Backup

## 6. データモデル設計
- `MusicTrack`: 管理対象ファイル 1 件。実ファイル位置、タグ、アートワーク参照、更新日時を保持
- `TrackTagSnapshot`: 編集対象の基本タグ
- `AlbumSummary`: Track 群から導出されるコレクション単位
- `NearDuplicateIssue`: 表記ゆれ候補
- `BatchEditDraft`: album 単位の一括編集下書き
- `CollectionTemplate`: 自動生成テンプレートと手動選択テンプレート
- `LibrarySnapshot`: ローカル JSON 永続化

## 7. ディレクトリ構成
```text
Jacke-ru/
├── AGENTS.md
├── README.md
├── project.yml
├── docs/
│   ├── product-plan.md
│   ├── research.md
│   ├── retrospective.md
│   └── status.md
├── Jackeru/
│   ├── App/
│   ├── Models/
│   ├── Services/
│   ├── Views/
│   └── Resources/
└── JackeruTests/
```

## 8. View / Model / Service の責務分離
- `View`: 状態表示、ナビゲーション、入力
- `Model`: タグ、アルバム集約、異常検出、フィルタ条件
- `Service`: import、タグ読書き、正規化、バックアップ、永続化
- `LibraryStore`: UI と Service の橋渡しをするアプリケーション状態

## 9. UIデザイン方針
- ダーク基調の背景グラデーション
- ジャケット画像を最も強い視覚要素に置く
- ガラス表現はカード、検索、ツールバー、CTA のみ
- タイポグラフィは serif 混じりで少し作品性を出す
- 過度な装飾を避け、CD 棚やオーディオラックの静けさを優先

## 10. 実装優先順位
1. ローカル import と永続化
2. タグ読込 / 保存
3. アートワーク正規化と一括適用
4. 棚表示と未設定アートワーク検出
5. 表記ゆれ候補とバックアップ復元
6. ローカル再生の補助導線拡張
7. テンプレート共有機能

## 11. 最小構成のSwiftUIコード例
実装済みコードは [JackeruApp.swift](../Jackeru/App/JackeruApp.swift) と [RootView.swift](../Jackeru/Views/RootView.swift) を参照。`TabView` を軸に Home / Shelf / Artwork Inbox を切り、`LibraryStore` に import と編集処理を集約しています。

## 12. 将来的な発展余地
- よく聴いた盤のような派生テンプレート
- SNS 用の静かな画像シェアの高品位化
- リスニングログとの軽い連携
- AirPlay / ReplayGain / 波形表示

## 13. App Store向けの短い紹介文
ローカル音源を整えて、アルバムとして美しく持つための音楽コレクションアプリ。タグ編集、ジャケット整理、棚表示までを静かに心地よく。
