# Clippy for Mac

**スクリーンショットを読み取るクリップボードマネージャー。**
コピーしたものは何でも、あとから見つけられます。画像の中で見ただけのテキストでも。
無料、オープンソース、そしてコピーした内容があなたのMacの外に出ることはありません。

<p align="center">
  <img src="screenshots/01-main-popover.png" alt="メニューバーに表示されるClippyのクリップボード履歴" width="420">
</p>

<p align="center">
  <a href="https://github.com/yarasaa/Clippy/releases/latest">
    <img src="https://img.shields.io/github/v/release/yarasaa/Clippy?label=download&style=flat-square&color=E8833A" alt="最新リリース">
  </a>
  <a href="https://github.com/yarasaa/Clippy/blob/main/LICENSE">
    <img src="https://img.shields.io/github/license/yarasaa/Clippy?style=flat-square&color=E8833A" alt="ライセンス">
  </a>
  <img src="https://img.shields.io/badge/macOS-13%2B-E8833A?style=flat-square" alt="macOS 13+">
  <a href="https://buymeacoffee.com/12hrsofficp">
    <img src="https://img.shields.io/badge/buy%20me%20a-coffee-E8833A?style=flat-square" alt="コーヒーを買う">
  </a>
</p>

<p align="center">
  <a href="https://github.com/yarasaa/Clippy/releases/latest"><b>Mac版をダウンロード</b></a>
  · 無料 · macOS 13以降 · Developer ID署名・Apple公証済み
</p>

**🌐** [English](../README.md) · [Türkçe](README.tr.md) · [日本語](README.ja.md) · [简体中文](README.zh.md)

---

## Clippyを選ぶ理由

### 🔍 スクリーンショットの中を検索

コピーした画像はすべて、Apple VisionによりMac上で30以上の言語で読み取られます。
スクリーンショットやエラーダイアログ、スライドで見ただけの言葉を検索すれば、
すぐに見つかります。

<p align="center">
  <img src="screenshots/27-searchable-ocr.png" alt="スクリーンショットを中のテキストで検索" width="420">
</p>

### 🖍 共有する前に機密情報を見つける

Clippyはテキストとスクリーンショットの中から、カード番号、IBAN、APIキーを
見つけます。カード番号とIBANは本来のチェックサムで検証されるため、無関係な
数字の並びは検出されません。エディターでスクリーンショットを開くと、Clippyが
見つけたものを示し、ワンクリックですべてを黒い矩形で隠します。

<p align="center">
  <img src="screenshots/28-ocr-badges.png" alt="スクリーンショット上で見つかった機密データ" width="420">
</p>

### 💬 クリップボードに質問

> *「あの電話番号は」* · *「昨日のリンク」* · *「ピン留めしたもの」*

Clippyは探している項目を見つけ、根拠となった項目と一緒に答えを表示します。
番号、リンク、住所はコピーした元のテキストからそのまま取り出され、モデルが
書き直すことはありません。macOS 26ではApple Intelligenceによりデバイス上で
動作し、Ollamaや自分のAPIキーでも使えます。

<p align="center">
  <img src="screenshots/32-ask.png" alt="クリップボード履歴についてClippyに質問する" width="420">
</p>

---

## その他の機能

- ✍️ **スクリーンショットエディター**：20以上の注釈ツール
- ⚡ **Quick Preview**：ホットキー一つで、フローティングウィンドウから最近の項目を貼り付け
- ✨ **AI変換**：要約、翻訳、文法の修正、コードやエラー画面の説明
- 🧩 **自動展開スニペット**：キーワードを入力するとテキストが自動で入力される
- 🔎 **画面からテキスト取得**：⌘⇧2を押して画面の任意の範囲をドラッグすると、テキストを取得
- 🪟 **Dockプレビューとアプリスイッチャー**：Dockと⌘⇥のウィンドウサムネイル
- 🔐 **ロックしたアイテム**：ディスク上で暗号化され、Touch IDで表示
- 📌 **画面にピン留め**：任意の画像を他のウィンドウの上に固定
- 📐 テンプレート · 🏷 自動タイトル · 🔤 Live Text · 📱 スマホに送る · 🗂 ファイルコンバーター · 📦 Shelf

| スクリーンショットエディター | Quick Preview | Dockプレビュー |
|:---:|:---:|:---:|
| <img src="screenshots/14-editor.png" alt="スクリーンショットエディター" width="260"> | <img src="screenshots/13-quick-preview.png" alt="Quick Previewオーバーレイ" width="260"> | <img src="screenshots/17-dock-preview.png" alt="Dockプレビューのサムネイル" width="260"> |

**すべての機能の詳細 → [FEATURES.ja.md](FEATURES.ja.md)**

---

## インストール

1. **[Releases](https://github.com/yarasaa/Clippy/releases/latest)** から最新の `.dmg` をダウンロードします。
2. 開いて **Clippy.app** を **アプリケーション** フォルダにドラッグします。
3. Clippyを起動します。短いオンボーディングがセットアップを案内します。

ClippyはDeveloper IDで署名され、Appleによる公証を受けています。アップデートは
[Sparkle](https://sparkle-project.org/) を通じてアプリ内に届き、暗号署名されて
いるため、本物のClippyだけがあなたのコピーを更新できます。今すぐ確認するには:
**Settings → General → Check Now**。

<details>
<summary>ソースからビルド</summary>

```bash
git clone https://github.com/yarasaa/Clippy.git
cd Clippy
open Clippy.xcodeproj
# Xcodeで Product → Run (⌘R)
```

要件: macOS 13+、Xcode 16+、Swift 5.9+。

</details>

---

## Clippyが権限を求める理由

| 権限 | Clippyの用途 | 許可しない場合 |
|---|---|---|
| **アクセシビリティ** | 使用中のアプリへの貼り付け、キーワード入力時のスニペット入力、Dockプレビュー | 履歴の閲覧、検索、コピーは引き続き使えます。Clippyが代わりに貼り付けや入力をできなくなるだけです |
| **画面収録** | スクリーンショットの撮影、画面からのテキスト取得、ライブウィンドウプレビュー | それ以外はすべて動作します。これらの機能はオフのままです |

---

## プライバシー

Clippyが保存するものはすべて、あなたのMacのユーザーアカウント内に留まります。

- **アカウント、アナリティクス、テレメトリはありません。**
- **ネットワークを使うのは**、アップデートの確認と、あなたが有効にしたAI
  プロバイダーだけです。Apple IntelligenceとOllamaはローカルで動作します。
  私たちの言葉を信じる必要はありません。アプリ内でネットワークリクエストを
  行う唯一のファイルは [`AIService.swift`](../Clippy/Managers/AI/AIService.swift) です。
- **ロックしたアイテム**は、キーチェーンに保管された鍵でAES-GCMによりディスク上で
  暗号化されます。表示、コピー、貼り付けにはTouch IDまたはパスワードが必要です。

---

## キーボードショートカット

すべて **Settings → Shortcuts** から変更できます。

| アクション | デフォルト |
|---|---|
| Clippyの表示/非表示 | `⌘⇧V` |
| Quick Preview | `⌘⌥V` |
| スクリーンショット撮影 | `⌘⇧S` |
| 画面からテキスト取得 | `⌘⇧2` |
| Sequential Copy | `⌘⇧C` |
| App Switcher | `⌘⇥` (有効時) |

履歴内: `↑` `↓` で移動、`⏎` で貼り付け、`⌘1`–`⌘9` で項目を直接貼り付け、`esc` で閉じる。

---

## 貢献

バグ報告やアイデア: [GitHub Issues](https://github.com/yarasaa/Clippy/issues)。
コード: forkしてブランチを作り、`main` にPRを送ってください。大きな変更の場合は、まずissueを開いてください。

## サポート

Clippyが役に立っているなら、コーヒー一杯が開発の支えになります:
[buymeacoffee.com/12hrsofficp](https://buymeacoffee.com/12hrsofficp)

[Sparkle](https://sparkle-project.org/) と [HotKey](https://github.com/soffes/HotKey) を使って開発されています。

## ライセンス

Clippyは [MITライセンス](../LICENSE) のオープンソースソフトウェアです。

Copyright (c) 2025 Mehmet Akbaba
