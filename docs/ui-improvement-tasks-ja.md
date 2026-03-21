# UI改善タスク

更新日: 2026-03-22

## 前提
`ジャケる` の主役はタグ編集とコレクションであり、再生は確認と鑑賞の補助に留める。

そのため、画面改善でも以下を崩さない。
- Home の主役は「次に整えること」
- Shelf の主役は「棚として眺めること」
- Artwork Inbox の主役は「未完成を片付けること」
- Album Detail の主役は「作品を完成させること」
- Track Editor の主役は「迷わず直すこと」

## 再生 UX の固定ルール
- 15 秒スキップは入れない
- シャッフル再生は入れない
- ループ再生は入れる
- 再生操作は必要最低限に絞る
- Now Playing は別アプリのように自己主張させない

## 現在できていること
- Home で最近触った作品と最近編集曲を再生できる
- Shelf でジャケット単位の補助再生ができる
- Artwork Inbox で `整える / 再生` の導線がある
- Album Detail でアルバム再生と曲単位再生ができる
- Track Editor で試聴できる
- Mini Player と Now Playing Sheet がある
- Now Playing からアルバム詳細とタグ編集へ戻れる

## 優先タスク
### P1
- Now Playing にループ切り替えを入れる
- Track Editor から 15 秒スキップを撤去する
- Now Playing から 15 秒スキップを撤去する
- ループ状態が分かる小さな表示を入れる

### P2
- Home のヒーローを少し縮めて、`Recently Touched` をさらに見つけやすくする
- Home の `Needs Artwork` カードを「今やること」としてもう少し強く見せる
- Shelf の再生中アルバム表示をもう少し自然にする
- Artwork Inbox の `整える` を主 CTA としてもっと視認しやすくする

### P3
- Album Detail で `完成度` と `再生` の視線誘導を整理する
- Track Editor のフォームを `基本タグ` と `詳細タグ` で分ける
- Mini Player の高さと余白を TabBar との干渉が少ない形に微調整する

## 実装メモ
- ループは `off / album / one` の 3 状態を基本にする
- Track Editor ではループ切り替えを主役にしない
- ループの入口はまず Now Playing に置く
- Album Detail では必要なら状態テキストだけ見せる

## 後回し
- バックグラウンド再生
- ロック画面操作
- queue 永続化
- AirPlay
- ReplayGain
- 波形表示
