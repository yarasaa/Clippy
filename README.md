# Clippy for Mac

**The clipboard manager that reads your screenshots.**
Copy anything and find it again, even text you only ever saw in a picture.
Free, open source, and nothing you copy leaves your Mac.

<p align="center">
  <img src="docs/screenshots/01-main-popover.png" alt="Clippy's clipboard history in the menu bar" width="420">
</p>

<p align="center">
  <a href="https://github.com/yarasaa/Clippy/releases/latest">
    <img src="https://img.shields.io/github/v/release/yarasaa/Clippy?label=download&style=flat-square&color=E8833A" alt="Latest release">
  </a>
  <a href="https://github.com/yarasaa/Clippy/blob/main/LICENSE">
    <img src="https://img.shields.io/github/license/yarasaa/Clippy?style=flat-square&color=E8833A" alt="License">
  </a>
  <img src="https://img.shields.io/badge/macOS-13%2B-E8833A?style=flat-square" alt="macOS 13+">
  <a href="https://buymeacoffee.com/12hrsofficp">
    <img src="https://img.shields.io/badge/buy%20me%20a-coffee-E8833A?style=flat-square" alt="Buy me a coffee">
  </a>
</p>

<p align="center">
  <a href="https://github.com/yarasaa/Clippy/releases/latest"><b>Download for Mac</b></a>
  · Free · macOS 13 or later · Signed and notarized by Apple
</p>

**🌐** [English](README.md) · [Türkçe](docs/README.tr.md) · [日本語](docs/README.ja.md) · [简体中文](docs/README.zh.md)

---

## Why Clippy?

### 🔍 Search inside your screenshots

Every image you copy is read on your Mac with Apple Vision, in more than 30
languages. Search for a word you only ever saw in a screenshot, an error
dialog or a slide, and it comes right up.

<p align="center">
  <img src="docs/screenshots/27-searchable-ocr.png" alt="Searching screenshots by the text inside them" width="420">
</p>

### 🖍 Catch secrets before you share

Clippy spots card numbers, IBANs and API keys in text and in screenshots.
Card numbers and IBANs are checked against their real checksums, so random
digits aren't flagged. Open a screenshot in the editor and Clippy points at
what it found, then covers all of it in one click with solid black boxes.

<p align="center">
  <img src="docs/screenshots/28-ocr-badges.png" alt="Sensitive data found on a screenshot" width="420">
</p>

### 💬 Ask your clipboard

> *"what was that phone number"* · *"the link from yesterday"* · *"my pinned items"*

Clippy finds the item you mean and shows the answer next to the items it came
from. Numbers, links and addresses are taken word for word from what you
copied, never retyped by a model. Runs on-device with Apple Intelligence on
macOS 26, or with Ollama or your own API key.

<p align="center">
  <img src="docs/screenshots/32-ask.png" alt="Asking Clippy a question about clipboard history" width="420">
</p>

---

## Also included

- ✍️ **Screenshot editor** with 20+ annotation tools
- ⚡ **Quick Preview**: paste a recent item from a floating overlay with one hotkey
- ✨ **AI transformations**: summarize, translate, fix grammar, explain code or an error screenshot
- 🧩 **Snippets** that type themselves when you enter their keyword
- 🔎 **Screen Text Grab**: press ⌘⇧2, drag over any part of the screen, get the text
- 🪟 **Dock Preview and App Switcher**: window thumbnails for the Dock and ⌘⇥
- 🔐 **Locked items**: encrypted on disk, revealed with Touch ID
- 📌 **Pin to Screen**: float any image above your other windows
- 📐 Templates · 🏷 Automatic titles · 🔤 Live Text · 📱 Send to Phone · 🗂 File Converter · 📦 Shelf

| Screenshot editor | Quick Preview | Dock Preview |
|:---:|:---:|:---:|
| <img src="docs/screenshots/14-editor.png" alt="Screenshot editor" width="260"> | <img src="docs/screenshots/13-quick-preview.png" alt="Quick Preview overlay" width="260"> | <img src="docs/screenshots/17-dock-preview.png" alt="Dock Preview thumbnails" width="260"> |

**Every feature in detail → [FEATURES.md](docs/FEATURES.md)**

---

## Install

1. Download the latest `.dmg` from **[Releases](https://github.com/yarasaa/Clippy/releases/latest)**.
2. Open it and drag **Clippy.app** to **Applications**.
3. Launch Clippy. A short onboarding gets you set up.

Clippy is signed with a Developer ID and notarized by Apple. Updates arrive
inside the app through [Sparkle](https://sparkle-project.org/) and are
cryptographically signed, so only the real Clippy can update your copy.
To check now: **Settings → General → Check Now**.

<details>
<summary>Build from source</summary>

```bash
git clone https://github.com/yarasaa/Clippy.git
cd Clippy
open Clippy.xcodeproj
# Product → Run (⌘R) in Xcode
```

Requirements: macOS 13+, Xcode 16+, Swift 5.9+.

</details>

---

## Why Clippy asks for permissions

| Permission | What Clippy uses it for | If you say no |
|---|---|---|
| **Accessibility** | Pasting into the app you're using, typing snippets when you enter their keyword, and Dock Preview | You can still browse, search and copy your history. Clippy just can't paste or type for you |
| **Screen Recording** | Taking screenshots, Screen Text Grab, and live window previews | Everything else works. Those features stay off |

---

## Privacy

Everything Clippy keeps stays on your Mac, under your user account.

- **No account, no analytics, no telemetry.**
- **The network is used only** for update checks and for AI providers you turn on.
  Apple Intelligence and Ollama run locally. Don't take our word for it: the only
  file in the app that makes network requests is
  [`AIService.swift`](Clippy/Managers/AI/AIService.swift).
- **Locked items** are encrypted on disk with AES-GCM under a key kept in your
  Keychain. Revealing, copying or pasting one asks for Touch ID or your password.

---

## Keyboard shortcuts

All of them can be changed in **Settings → Shortcuts**.

| Action | Default |
|---|---|
| Show/Hide Clippy | `⌘⇧V` |
| Quick Preview | `⌘⌥V` |
| Take Screenshot | `⌘⇧S` |
| Screen Text Grab | `⌘⇧2` |
| Sequential Copy | `⌘⇧C` |
| App Switcher | `⌘⇥` (when enabled) |

In the history: `↑` `↓` to move, `⏎` to paste, `⌘1`–`⌘9` to paste an item directly, `esc` to close.

---

## Contributing

Bugs and ideas: [GitHub Issues](https://github.com/yarasaa/Clippy/issues).
Code: fork, branch, and open a PR against `main`. For larger changes, open an issue first.

## Support the work

If Clippy makes your day easier, a coffee keeps it going:
[buymeacoffee.com/12hrsofficp](https://buymeacoffee.com/12hrsofficp)

Built with [Sparkle](https://sparkle-project.org/) and [HotKey](https://github.com/soffes/HotKey).

## License

Clippy is open source under the [MIT License](LICENSE).

Copyright (c) 2025 Mehmet Akbaba
