# iPhone実機テストチェックリスト

更新日: 2026-03-22

## 目的
`ジャケる` を iPhone 実機で確認する際に、署名設定から主要機能確認まで迷わず進められるようにする。

このチェックリストは以下を対象にする。
- 初回の実機インストール
- import とタグ編集の基本動作確認
- アートワーク編集の確認
- 再生導線とループ再生の確認
- バックアップ復元の確認

## 事前準備
### Mac 側
- Xcode がインストールされている
- Apple ID で Xcode にサインイン済み
- この repo をローカルに開ける

### iPhone 側
- iPhone が Mac に接続できる
- `Developer Mode` を有効化できる
- Files アプリにテスト用音源を入れてある
- 写真アプリか Files にテスト用ジャケット画像を用意してある

## Xcode設定
1. [Jackeru.xcodeproj](../Jackeru.xcodeproj) を Xcode で開く
2. `Jackeru` target を選ぶ
3. `Signing & Capabilities` を開く
4. `Team` に自分の Personal Team か開発チームを設定する
5. `Bundle Identifier` が衝突する場合は自分用に変更する
6. 実行先を接続した iPhone に変更する
7. `Cmd + R` でビルドと実行を行う

## 実機導入時の確認
- 初回インストールで署名エラーが出ない
- iPhone 側でアプリがインストールされる
- 必要に応じて開発者信頼の許可ができる
- アプリ起動時にクラッシュしない

## 主要確認フロー
### 1. 初回起動
- オンボーディングが表示される
- `Files から始める` または終了導線が動く
- Home が表示される

### 2. 音源取り込み
- Files picker が開く
- `mp3` を取り込める
- `m4a` を取り込める
- `flac` を取り込める
- `wav` を取り込める
- import 後に Home / Shelf / Artwork Inbox に反映される

### 3. Shelf と Artwork Inbox
- Shelf でアルバムが棚表示される
- Artwork Inbox で未完成アルバムが見える
- `整える` ボタンで Album Detail に遷移する
- Shelf と Artwork Inbox の補助再生ボタンが動く

### 4. Album Detail
- アルバムジャケットと完成度が表示される
- `再生` が動く
- `先頭から` が動く
- 曲ごとの再生ボタンが動く
- 曲タップで Track Editor が開く
- 再生中トラック表示が切り替わる

### 5. Track Editor
- タグ入力欄が表示される
- `試聴する` が動く
- 再生位置スライダーが動く
- 15秒スキップが存在しない
- `Save` 後に内容が保持される

### 6. アートワーク編集
- 写真ライブラリから画像を選べる
- Files から画像を選べる
- クリップボードから画像を使える
- 保存後にジャケットが反映される
- `同じアルバムにも適用` が動く

### 7. Mini Player と Now Playing
- 再生開始後に Mini Player が出る
- Mini Player の再生 / 一時停止が動く
- Mini Player タップで Now Playing が開く
- Now Playing で `前へ / 再生 / 次へ` が動く
- ループ切り替えが `オフ -> アルバム -> 1曲 -> オフ` で切り替わる
- シャッフル操作が存在しない
- `アルバムを開く` が動く
- `タグを編集` が動く

### 8. バックアップ復元
- Track Editor の `最新バックアップを復元` が表示される
- 復元後にタグ内容が戻る
- 復元後にクラッシュしない

## 合格ライン
- import、タグ保存、アートワーク保存、再生、ループ、復元がすべてクラッシュなしで動く
- `mp3 / m4a / flac / wav` が少なくとも 1 曲ずつ取り込める
- 再生導線が Home / Shelf / Artwork Inbox / Album Detail / Track Editor / Mini Player / Now Playing でつながっている
- `15秒スキップなし` `シャッフルなし` `ループあり` の方針どおりになっている

## 既知の未確認事項
- バックグラウンド再生
- ロック画面操作
- queue 永続化
- AirPlay
- ReplayGain

## 実機テスト結果記録欄
### 日付
- 

### 端末
- 

### iOS
- 

### 確認済み
- 

### 問題
- 

### 次の対応
- 
