# Clippy for Mac

**能读懂截图的剪贴板管理器。**
复制过的任何东西都能再找回来，哪怕是你只在图片里见过的文字。
免费、开源，你复制的内容不会离开你的 Mac。

<p align="center">
  <img src="screenshots/01-main-popover.png" alt="菜单栏中的 Clippy 剪贴板历史" width="420">
</p>

<p align="center">
  <a href="https://github.com/yarasaa/Clippy/releases/latest">
    <img src="https://img.shields.io/github/v/release/yarasaa/Clippy?label=download&style=flat-square&color=E8833A" alt="最新版本">
  </a>
  <a href="https://github.com/yarasaa/Clippy/blob/main/LICENSE">
    <img src="https://img.shields.io/github/license/yarasaa/Clippy?style=flat-square&color=E8833A" alt="许可证">
  </a>
  <img src="https://img.shields.io/badge/macOS-13%2B-E8833A?style=flat-square" alt="macOS 13+">
  <a href="https://buymeacoffee.com/12hrsofficp">
    <img src="https://img.shields.io/badge/buy%20me%20a-coffee-E8833A?style=flat-square" alt="请我喝咖啡">
  </a>
</p>

<p align="center">
  <a href="https://github.com/yarasaa/Clippy/releases/latest"><b>下载 Mac 版</b></a>
  · 免费 · macOS 13 及以上 · Developer ID 签名，经 Apple 公证
</p>

**🌐** [English](../README.md) · [Türkçe](README.tr.md) · [日本語](README.ja.md) · [简体中文](README.zh.md)

---

## 为什么选择 Clippy?

### 🔍 在截图里搜索文字

你复制的每张图片都会在 Mac 上用 Apple Vision 识别，支持 30 多种语言。
只在截图、错误弹窗或幻灯片里见过的词，搜一下就能找到。

<p align="center">
  <img src="screenshots/27-searchable-ocr.png" alt="按截图中的文字搜索" width="420">
</p>

### 🖍 分享前发现敏感信息

Clippy 能在文本和截图中发现银行卡号、IBAN 和 API 密钥。银行卡号和 IBAN
会按真实的校验规则验证，所以随机数字不会被误报。在编辑器中打开截图，
Clippy 会指出它找到的内容，并一键用纯黑方块全部遮盖。

<p align="center">
  <img src="screenshots/28-ocr-badges.png" alt="截图中发现的敏感数据" width="420">
</p>

### 💬 向剪贴板提问

> *"那个电话号码是多少"* · *"昨天的那个链接"* · *"我置顶的内容"*

Clippy 会找到你要的条目，并把答案连同它所依据的条目一起显示。号码、链接和
地址都从你复制的原文中逐字提取，不会由模型重写。在 macOS 26 上可通过
Apple Intelligence 完全在设备上运行，也可以使用 Ollama 或你自己的 API 密钥。

<p align="center">
  <img src="screenshots/32-ask.png" alt="就剪贴板历史向 Clippy 提问" width="420">
</p>

---

## 还包含

- ✍️ **截图编辑器**：20 多种标注工具
- ⚡ **Quick Preview**：一个快捷键，从浮动窗口粘贴最近的条目
- ✨ **AI 转换**：总结、翻译、修正语法、解释代码或错误截图
- 🧩 **自动输入的片段**：输入关键词，文字自动填入
- 🔎 **屏幕取字**：按 ⌘⇧2，在屏幕任意区域拖选，取出其中的文字
- 🪟 **Dock 预览与应用切换器**：为 Dock 和 ⌘⇥ 提供窗口缩略图
- 🔐 **锁定条目**：在磁盘上加密，用 Touch ID 查看
- 📌 **固定到屏幕**：让任意图片浮在其他窗口之上
- 📐 模板 · 🏷 自动标题 · 🔤 实况文本 · 📱 发送到手机 · 🗂 文件转换器 · 📦 Shelf

| 截图编辑器 | Quick Preview | Dock 预览 |
|:---:|:---:|:---:|
| <img src="screenshots/14-editor.png" alt="截图编辑器" width="260"> | <img src="screenshots/13-quick-preview.png" alt="Quick Preview 浮层" width="260"> | <img src="screenshots/17-dock-preview.png" alt="Dock 预览缩略图" width="260"> |

**所有功能详解 → [FEATURES.zh.md](FEATURES.zh.md)**

---

## 安装

1. 从 **[Releases](https://github.com/yarasaa/Clippy/releases/latest)** 下载最新的 `.dmg`。
2. 打开它，把 **Clippy.app** 拖到“应用程序”文件夹。
3. 启动 Clippy，简短的引导会帮你完成设置。

Clippy 使用 Developer ID 签名，并经过 Apple 公证。更新通过
[Sparkle](https://sparkle-project.org/) 在应用内送达，并经过加密签名，所以只有
真正的 Clippy 才能更新你的副本。立即检查：**Settings → General → Check Now**。

<details>
<summary>从源码构建</summary>

```bash
git clone https://github.com/yarasaa/Clippy.git
cd Clippy
open Clippy.xcodeproj
# 在 Xcode 中 Product → Run (⌘R)
```

要求：macOS 13+、Xcode 16+、Swift 5.9+。

</details>

---

## Clippy 为什么需要这些权限

| 权限 | Clippy 用它做什么 | 如果你拒绝 |
|---|---|---|
| **辅助功能** | 粘贴到你正在使用的 App、输入关键词时自动输入片段，以及 Dock 预览 | 你仍然可以浏览、搜索和复制历史记录，只是 Clippy 无法替你粘贴或输入 |
| **屏幕录制** | 截图、屏幕取字和实时窗口预览 | 其他功能都正常，这些功能保持关闭 |

---

## 隐私

Clippy 保存的一切都留在你的 Mac 上，位于你自己的用户账户下。

- **没有账号、没有分析、没有遥测。**
- **只有**检查更新和你启用的 AI 服务商会用到网络。Apple Intelligence 和
  Ollama 在本地运行。不必只听我们说：应用中唯一发起网络请求的文件是
  [`AIService.swift`](../Clippy/Managers/AI/AIService.swift)。
- **锁定条目**使用保存在钥匙串中的密钥，以 AES-GCM 在磁盘上加密。查看、复制
  或粘贴时需要 Touch ID 或密码。

---

## 键盘快捷键

全部可在 **Settings → Shortcuts** 中修改。

| 操作 | 默认 |
|---|---|
| 显示/隐藏 Clippy | `⌘⇧V` |
| Quick Preview | `⌘⌥V` |
| 截图 | `⌘⇧S` |
| 屏幕取字 | `⌘⇧2` |
| Sequential Copy | `⌘⇧C` |
| App Switcher | `⌘⇥` (启用时) |

在历史中：`↑` `↓` 移动，`⏎` 粘贴，`⌘1`–`⌘9` 直接粘贴某一项，`esc` 关闭。

---

## 贡献

Bug 和想法：[GitHub Issues](https://github.com/yarasaa/Clippy/issues)。
代码：fork、新建分支，然后向 `main` 发 PR。较大的改动请先开 issue 讨论。

## 支持这个项目

如果 Clippy 让你的工作更轻松，一杯咖啡就能让它继续下去：
[buymeacoffee.com/12hrsofficp](https://buymeacoffee.com/12hrsofficp)

基于 [Sparkle](https://sparkle-project.org/) 和 [HotKey](https://github.com/soffes/HotKey) 构建。

## 许可证

Clippy 以 [MIT 许可证](../LICENSE) 开源。

Copyright (c) 2025 Mehmet Akbaba
