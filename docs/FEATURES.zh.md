# Clippy 功能

Clippy 能做的一切，都在这里详细介绍。简要介绍和下载请看 [README](README.zh.md)。

**🌐** [English](FEATURES.md) · [Türkçe](FEATURES.tr.md) · [日本語](FEATURES.ja.md) · [简体中文](FEATURES.zh.md)

**目录** — [功能](#功能) · [设置](#设置) · [键盘快捷键](#键盘快捷键) · [隐私](#隐私) · [首次启动](#首次启动)

---

## 功能

### 智能剪贴板历史

每次复制都会被智能地捕获和呈现:

- **文本** 显示源应用、时间和前几行
- **URL** 获得主机标签和完整 URL 预览
- **颜色** 显示实时色样和 HEX
- **代码** 以语言标签和等宽字体呈现
- **JSON** 将结构折叠为单行
- **图片** 作为带尺寸的全幅缩略图显示

<p align="center">
  <img src="screenshots/01-main-popover.png" alt="混合内容的主面板" width="420">
</p>

悬停在任意卡片上即可显示转换、星标、固定和粘贴操作。

<p align="center">
  <img src="screenshots/02-card-hover.png" alt="卡片悬停操作" width="420">
</p>

### 💬 向剪贴板提问

别再为了找那一条复制过的内容翻列表了，直接问：

> *"那个电话号码是多少"* · *"昨天的那个链接"* · *"我置顶的内容"*

Clippy 会理解你在问什么 — 时间范围、内容类型、来自哪个 App — 按**语义**而不是关键词重合度排序你的历史，并把答案连同它所依据的条目一起呈现。

具体的值不是让模型重新写一遍，而是从原文中**逐字**提取的。所以电话号码永远是你当初复制的那个号码。

在 macOS 26 上可通过 Apple Intelligence 完全在设备上运行，也支持通过 Ollama 使用本地模型或云端服务商；未配置任何模型时，会回退到设备本地的匹配。

<p align="center">
  <img src="screenshots/32-ask.png" alt="就剪贴板历史向 Clippy 提问" width="420">
</p>

### 🔍 可搜索的截图（自动 OCR）

复制任意图片，Clippy 会在后台读取其中的文字 — 在设备上、私密且免费。搜索一个你只在截图里*见过*的词，它立刻就会出现。由 Apple Vision 驱动，无需设置即可自动识别 **30 多种语言**。

<p align="center">
  <img src="screenshots/27-searchable-ocr.png" alt="按 OCR 文字搜索截图" width="420">
</p>

### 🔎 屏幕取字

按 **⌘⇧2**，在屏幕任意区域拖选，其中的文字会直接进入剪贴板。视频里的字、不让选中的 PDF、别人发来的截图 — 只要你看得见，就能复制。选区内的二维码也会一并识别。

特别适合:

- 视频里、或别人正在演示的幻灯片上的文字
- 不让你选中的 PDF
- 聊天里别人发来的截图
- 否则就得手动重打一遍的报错弹窗

### 🎯 智能内容识别

Clippy 会在**文本和截图**中发现可操作的内容，并将其变成一键操作:

- **📞 电话 / ✉️ 邮箱 / 🔗 网址** — 轻点即可拨号、发邮件或打开
- **📅 日期** — 直接加入日历
- **📍 地址** — 在地图中打开
- **🔒 敏感数据** — 检测信用卡、IBAN、API 密钥和 TC kimlik（带校验和验证）；含有此类内容的文本条目可直接从标记处锁定

<p align="center">
  <img src="screenshots/28-ocr-badges.png" alt="截图上的可操作标记与加密建议" width="420">
</p>

### 截图编辑器 — "Studio"

内置编辑器有自己独特的设计语言。左侧工具栏、中间实时画布、右侧
**上下文感知检查器** — 显示当前工具的属性或所选注释的详细信息。

<p align="center">
  <img src="screenshots/14-editor.png" alt="带 Inspector 的截图编辑器" width="720">
</p>

20+ 种工具,每一种都可实时配置:

- 5 种箭头样式和 5 种描边图案的 Arrow
- 粗体/斜体/对齐、对比度感知背景、盒子尺寸的 Text
- 3 种笔刷样式 (solid/dashed/marker) 的 Pen
- 圆角半径、填充模式、渐变的 Shapes
- 为箭头/矩形/椭圆提供手绘风格的 Sketch 模式
- 模糊、像素化、聚光、图钉 (编号标记)、表情、放大镜、标尺
- 像素精度放大镜和 9 种颜色格式复制选项的 Eyedropper
- 效果:背景内边距、阴影、圆角、边框、水印

### Quick Preview 浮层

在任何地方按下 Quick Preview 热键 (默认 **⌘⌥V**) 即可在浮动面板中
查看最近 10 个条目。数字键 `1`-`9` 直接粘贴,`↑↓` 导航,`esc` 关闭。

<p align="center">
  <img src="screenshots/13-quick-preview.png" alt="Quick Preview 浮层" width="380">
</p>

### AI 文本转换

在任何剪贴板条目上运行:Summarize、Expand、Fix Grammar、Translate
(30+ 种语言)、Bullet Points、Draft Email,以及针对代码的操作
(Explain、Add Comments、Find Bugs、Optimize)。

选择你的提供商:

- **Apple Intelligence** — 在 macOS 26+ 上为默认。完全在设备上运行，
  无需 API 密钥、无需注册，任何数据都不会离开你的 Mac
- **Ollama** — 完全本地、免费、私密
- **OpenAI**、**Anthropic**、**Google Gemini** — 自带 API 密钥

<p align="center">
  <img src="screenshots/30-apple-intelligence.png" alt="选择 Apple Intelligence 的 AI 设置 — 设备端模型已就绪" width="520">
</p>

还内置了文本实用工具:Base64 编码/解码、大小写转换、JSON 格式化/压缩、
去除重复行、合并行。

<p align="center">
  <img src="screenshots/09-ai-menu.png" alt="带 AI 操作的转换菜单" width="340">
</p>

### Dock 预览 & 应用切换器

悬停 Dock 上的任意应用,即可看到 Windows 11 风格的缩略图 — 编号键盘
提示、内嵌标题栏,以及 (可选) 5 FPS 实时流。

<p align="center">
  <img src="screenshots/17-dock-preview.png" alt="Dock 预览" width="520">
</p>

### 自动输入的片段

将任何文本保存为带关键字的可复用片段。在 Mac 的任何地方输入 `;keyword` —
Clippy 会检测触发字符、删除它,并粘贴展开后的内容。TextExpander 的体验,
内置且免费。

<p align="center">
  <img src="screenshots/07-snippets-tab.png" alt="Snippets 选项卡" width="420">
</p>

每个片段都有自己的详情窗口:关键字、应用范围、模板正文,以及实时使用
统计 (触发次数、最后使用时间)。

<p align="center">
  <img src="screenshots/24-snippet-detail.png" alt="带有模板和使用统计的片段详情窗口" width="640">
</p>

**动态占位符** — 在粘贴的瞬间自动解析:

| 占位符 | 展开为 |
|---|---|
| `{{DATE}}` | 今天的日期 `yyyy-MM-dd` |
| `{{TIME}}` | 当前时间 `HH:mm:ss` |
| `{{DATETIME}}` | 日期+时间 `yyyy-MM-dd HH:mm` |
| `{{UUID}}` | 新生成的随机 UUID |
| `{{CLIPBOARD}}` | 最近一次复制的文本 |
| `{{RANDOM:1-100}}` | 指定范围内的随机整数 |
| `{{FILE:~/notes.txt}}` | 本地文件的内容 |
| `{{SHELL:date +%s}}` | shell 命令的输出 |
| `{{MY_NAME}}` | 在 Settings → Snippets 中定义的自定义变量 |
| `{{;other}}` | 通过关键字调用另一个片段 (嵌套,最多 5 层) |

**填空式参数** — 用单花括号在粘贴时弹出小表单:

```
你好 {name},

附件是 {project:choice:网站,应用,咨询} 项目的发票 #{number:number}。
截止日期: {due:date}。

{signature=此致,\nMehmet}
```

输入 `;invoice`,弹出一个简短对话框包含文本框、数字输入、下拉菜单、
日期选择器,以及预填充的签名。底部的实时 **Preview** 面板会随着你的
输入显示最终文本。点击 **Paste** — 每个占位符都会被替换并插入到
当前聚焦的应用中。

<p align="center">
  <img src="screenshots/25-snippet-parameter-dialog.png" alt="带有实时预览的参数输入对话框" width="440">
</p>

支持的参数类型:
`{name}`、`{name:text}`、`{name:number}`、`{name:date}`、`{name:time}`、
`{name:choice:A,B,C}`,以及使用 `{name=default}` 为任意类型预设默认值。

**全局变量** — 在 **Settings → Snippets → Variables** 中一次性定义
可复用的占位符 (`{{MY_NAME}}`、`{{MY_EMAIL}}`、`{{MY_COMPANY}}` 等),
即可在任何片段中引用。修改一次变量,所有片段自动采用新值。

<p align="center">
  <img src="screenshots/26-snippet-variables.png" alt="Settings 中的自定义片段变量" width="640">
</p>

**应用范围限定** — 将片段绑定到特定应用 (例如 Mail + Outlook),
这样 `;signature` 只在你想要的地方触发。

**嵌套组合** — 用小片段拼出更大的模板 (例如邮件正文里组合
`{{;greeting}}` + `{{;signature}}`)。

**使用频率追踪** — Clippy 记录每个片段的触发次数,在 detail inspector
中一眼看出你的高频片段。

### 实时搜索

输入即时筛选。占位符会根据当前选项卡调整
(Search clipboard… / Search snippets… / Search images…) —
你始终清楚自己在搜索什么。

<p align="center">
  <img src="screenshots/03-search.png" alt="实时搜索筛选" width="420">
</p>

### 固定 & 星标

固定的条目悬浮在 Recent 流之上,让你永远不会丢失重要内容 —
包括 Clippy 的 **加密内容** 条目,用于任何敏感信息。

<p align="center">
  <img src="screenshots/04-pinned.png" alt="带加密条目的固定区" width="420">
</p>

将你想长期保存的内容加星标,然后跳转到 Starred 选项卡只查看这些。

<p align="center">
  <img src="screenshots/05-starred.png" alt="Starred 选项卡" width="420">
</p>

### 按类型筛选

顶部的选项卡可将列表缩小到单一内容类型 — All、
**Images**、Snippets、Starred。

<p align="center">
  <img src="screenshots/06-images-tab.png" alt="仅图片选项卡" width="420">
</p>

### 右键菜单的强大功能

每张卡片都有丰富的上下文菜单:复制、粘贴、分享、颜色格式转换、星标、
固定、加密、合并图片、删除。

<p align="center">
  <img src="screenshots/08-context-menu.png" alt="右键上下文菜单" width="360">
</p>

### 详情窗口 — 操作栏 + 检查器

点击任何条目打开其详情窗口。左侧:常驻操作栏 (星标、固定、加密、分享、
删除)。中间:富文本编辑器。右侧:上下文感知检查器 (关键字、应用范围、
使用统计)。

<p align="center">
  <img src="screenshots/10-detail-url.png" alt="URL 详情窗口" width="520">
</p>

不同的内容类型有不同的处理方式 — JSON 有树状视图、Valid JSON 徽章和
Raw 切换按钮。

<p align="center">
  <img src="screenshots/11-detail-json.png" alt="JSON 详情视图" width="520">
</p>

颜色有专属卡片:发光的色样,以及可在 HEX、RGB、HSL 之间一键切换并
复制的菜单。

<p align="center">
  <img src="screenshots/12-detail-color.png" alt="颜色详情视图" width="520">
</p>

### 🏷 自动标题

每个条目都会有一个简短易读的标题，历史一眼就能扫完，而不是只看到一个 URL 的前 40 个字符。标题可被搜索，也可以在**设置 → 功能**中整体关闭。

### 🔤 实况文本

在详情窗口中打开任意截图，**直接在图片上**选中文字 — 就像"照片"应用一样。复制、点击链接，一气呵成。语言标记让你一眼看清 Clippy 识别出的语言。

<p align="center">
  <img src="screenshots/29-live-text.png" alt="用实况文本在截图上选中文字" width="640">
</p>

<p align="center">
  <img src="screenshots/31-language-badge.png" alt="带检测语言标记的截图" width="420">
</p>

### 🧩 模板

发票行、工单编号、日报 — Clippy 会注意到你反复复制同一*结构*的文本，并建议把它变成一个填好可变部分的模板。保存之前你可以先过目；关掉它，Clippy 就不再提。

比如，当你复制了几条这样的内容之后:

```
INV-2026-0142 · Acme Ltd · €1,240.00 · due 2026-08-15
INV-2026-0143 · Globex · €880.00 · due 2026-08-18
```

Clippy 会提议一个把可变部分变成字段的模板:

```
INV-{编号} · {公司} · €{金额} · due {日期}
```

### 📱 发送到手机

右键点击任意链接 →**发送到手机**。弹出一个二维码，举起相机，链接就在那边打开了。无需配对、无需账号、不经过网络往返。

<p align="center">
  <img src="screenshots/35-send-to-phone.png" alt="用于把链接发送到手机的二维码" width="420">
</p>

### 文件转换器

拖入文件,选择输出格式,批量转换:

- **图片:** PNG、JPEG、TIFF、BMP、GIF、HEIC、WEBP、PDF
- **文档:** RTF、HTML、TXT、PDF、Markdown、DOCX
- **音频:** M4A、WAV、AAC、AIFF、MP3、FLAC、CAF
- **视频:** MOV、MP4、M4V、AVI
- **数据:** JSON、YAML、XML、CSV、PLIST

<p align="center">
  <img src="screenshots/16-file-converter.png" alt="文件转换器" width="640">
</p>

### Shelf

跨应用随手可取的文件专属抽屉 — 下载、附件、样机、PDF。从任何地方将
文件拖到 Shelf;需要时再拖出。显示类型徽章 (PDF / ZIP / 文件夹 /
图片尺寸) 和批量操作。

<p align="center">
  <img src="screenshots/15-shelf.png" alt="Shelf 窗口" width="520">
</p>

---

### 🌍 语言角标

截图会带上 Clippy 识别出的语言的旗帜（🇹🇷 🇺🇸 🇯🇵 …）。

<p align="center">
  <img src="screenshots/31-language-badge.png" alt="截图上的语言角标" width="420">
</p>

## 设置

所有内容都可以从基于 NavigationSplitView 的单一 Settings 窗口进行配置 —
General、Features、AI、Shortcuts、Snippets、Windows、Privacy、About。

### General

登录时启动、主题、面板尺寸、可见选项卡、自动更新检查。

<p align="center">
  <img src="screenshots/19-settings-general.png" alt="Settings → General" width="520">
</p>

### Features

细粒度开关:自动代码检测、内容检测、去重、源应用追踪、截图编辑器、
OCR、文件转换器、Shelf、Quick Preview。

<p align="center">
  <img src="screenshots/20-settings-features.png" alt="Settings → Features" width="520">
</p>

### AI

选择提供商 (Ollama、OpenAI、Anthropic、Google Gemini)、粘贴 API 密钥、
选择模型、测试连接。底部的 available actions 精确告诉你 Clippy 在卡片上
会提供什么。

<p align="center">
  <img src="screenshots/21-settings-ai.png" alt="Settings → AI" width="520">
</p>

### Shortcuts

重新绑定每一个热键 — Show/Hide、Paste Selected、Quick Preview、
Sequential Copy/Paste、Clear Queue、Screenshot、App Switcher。

<p align="center">
  <img src="screenshots/22-settings-shortcuts.png" alt="Settings → Shortcuts" width="520">
</p>

### Windows (Dock 预览)

调整 Dock 预览:动画风格、预览尺寸、悬停延迟、触控板手势、窗口缓存、
最大缓存大小。

<p align="center">
  <img src="screenshots/23-settings-windows.png" alt="Settings → Windows" width="520">
</p>

---

## 键盘快捷键

全部可从 **Settings → Shortcuts** 重新绑定。

| 操作 | 默认 |
|---|---|
| 显示/隐藏 Clippy 面板 | `⌘⇧V` |
| Quick Preview 浮层 | `⌘⌥V` |
| 粘贴所有已选 | `⌘⏎` |
| Sequential Copy | `⌘⇧C` |
| Sequential Paste | `⌘⇧V` (覆盖) |
| 截图 | `⌘⇧S` |
| 屏幕取字 | `⌘⇧2` |
| App Switcher | `⌘⇥` (启用时) |

### 面板内

| 操作 | 按键 |
|---|---|
| 在历史中移动 | `↑` `↓` |
| 粘贴选中项 | `⏎` |
| 直接粘贴第 1–9 项 | `⌘1`–`⌘9` |
| 在搜索框和列表之间切换焦点 | `⇥` |
| 关闭 | `esc` |

面板打开时搜索框不会抢占焦点，所以 Clippy 一出现，数字快捷键就能用。

Quick Preview 浮层有自己的导航键 — `1`-`9` 粘贴、`↑↓` 移动、
`esc` 关闭。

---

## 隐私

Clippy 将所有内容存储在你的 Mac 上,位于你的用户账户下的 CoreData 中。

- **无网络调用**,除了:
  - 可选的 AI 转换 (仅在你启用时,且只发送给你选择的提供商 —
    Ollama 完全本地运行)
  - 对 `raw.githubusercontent.com/yarasaa/Clippy` 的自动更新检查
- **无分析、遥测或账号系统**
- **源应用追踪** 可在 Settings → Features 中禁用
- **锁定条目** — 锁定文本条目后,其内容会以 AES-GCM 加密存储在磁盘上,
  密钥保存在 Mac 的钥匙串中。查看、复制、粘贴或分享时会先要求 Touch ID
  (或登录密码)。你可以在 设置 → 隐私 中关闭该提示,或让一次验证在五分钟内
  持续有效 — 无论哪种方式,加密都保持开启。锁定图片会加密图片文件本身,
  而不仅仅是数据库记录 — 磁盘上的文件将无法读取,也不会保留缩略图。

---

## 首次启动

把 **Clippy.app** 拖到“应用程序”文件夹并打开后，简短的引导会帮你完成设置。

<p align="center">
  <img src="screenshots/18-onboarding.png" alt="引导界面" width="420">
</p>
