<div align="center">

# ClearRead

**真正零背景、只留透明文字的原生 macOS 极简 TXT 小说阅读器**

A pure-native macOS borderless, zero-background transparent TXT novel reader built with Swift & AppKit.

[![macOS](https://img.shields.io/badge/macOS-13.0%2B-000000?logo=apple&logoColor=white)](https://github.com/liyxianren/ClearRead/releases/latest)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20%26%20Intel-blue)](https://github.com/liyxianren/ClearRead/releases/latest)
[![Swift](https://img.shields.io/badge/Swift-AppKit-F05138?logo=swift&logoColor=white)](Sources/)
[![Size](https://img.shields.io/badge/App%20Size-%3C%201%20MB-brightgreen)](https://github.com/liyxianren/ClearRead/releases/latest)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

[**下载最新版 (Releases)**](https://github.com/liyxianren/ClearRead/releases/latest) · [**功能特性**](#-核心特性) · [**快捷键**](#️-快捷键一览) · [**源码编译**](#-从源码编译)

</div>

---

## 为什么做 ClearRead？

市面上的桌面「摸鱼阅读器」大多基于 Electron / WebView，动辄上百 MB、带各种广告或付费会员，或者总有一个去不掉的丑陋窗口底框。

**ClearRead** 用纯原生 **Swift + AppKit** 编写，零第三方依赖，安装包不到 **1 MB**，专注于把一件事做到极致：**在屏幕上干干净净地浮着可自由调透明度的纯小说文字，没有任何多余界面。**

---

## ✨ 核心特性

### 1. 真正无背景页面，只留透明文字
* **0% 默认背景透明度**：无标题栏、无边框、无阴影、无滚动条、**无 Dock 栏图标**（仅常驻顶部菜单栏）。
* **文字透明化自由调节**：支持 **`2%–100%`** 精细滑动调节 + 快捷档位（`15% / 35% / 60% / 90%`），也支持正文上直接 **`⌥ + 滚轮`** 无级微调。

### 2. 文字、排版与框体细节全可控
* **文字大小**：`10–48pt` 滑块 + `− / +` 逐点微调，支持正文上直接 **`⌘ + 滚轮`** 或 `⌘=` / `⌘-` 实时缩放。
* **大范围行间距与段间距**：**行间距 `0.55–4.00`** + **独立段间距 `0–40pt`** + **「去除正文空行」** 开关，从极度紧凑到宽松舒展都能调出来。
* **字体与伪装配色**：内置苹方（常规 / 细体 / 中等）、宋体、楷体、等宽 Menlo；提供 8 种浅/深背景伪装预设色、原生自定义调色盘，以及 **系统屏幕吸管**（可吸取 IDE、网页或壁纸颜色）。
* **自由调框大小**：直接拖拽文字区任意四边或四角即可缩放（拖拽瞬间闪现极细虚线框，松手即消失）；设置面板内也提供 **框宽度 / 框高度滑块** 及 **单行条 / 细长条 / 小方框 / 宽阅框** 一键预设。

### 3. 完整 TXT 阅读器体验
* **书架与批量导入（`⌘B`）**：支持多选导入或直接拖入多个 `.txt` 文件，自动记录每本书的当前章节、精确滚动位置与全书进度百分比。
* **自动编码识别**：自动兼容 **UTF-8 / UTF-16 / GB18030 (GBK) / Big5**，中文网文不乱码。
* **全文内容搜索（`⌘F`）**：后台异步检索全书正文，展示章节名与关键词上下文高亮片段；点击结果精准跳到该行并柔和标亮关键词。
* **增强章节目录（`⌘L`）**：智能识别常见中英文分章格式，支持章名筛选、正序 / 倒序切换。

### 4. 为上班摸鱼打磨的隐蔽细节
* **应用绑定（切出即隐藏）**：在设置里选择目标应用或一键点击 **「绑定当前」**，阅读器只在该应用处于前台时显示；一旦 `⌘Tab` 切换到其他软件（如微信、飞书、访达或会议软件），正文与辅助窗口瞬间自动消失，切回自动重现。
* **全局老板键（`⌘⌥B`）**：任意软件界面一键隐藏 / 显示全部窗口。
* **鼠标穿透（`⌘⌥T`）**：开启后鼠标直接穿透文字操作下层表格、代码或网页。
* **移出自动隐藏**：可选开关，鼠标移出文字框自动隐形，移入即显现。
* **纯本地隐私安全**：不联网、无账号、无统计，所有小说与进度仅保存在本机。

---

## 📦 下载与安装

1. 前往 [**Releases 页面**](https://github.com/liyxianren/ClearRead/releases/latest) 下载最新的通用安装包（同时支持 Apple Silicon M 系列与 Intel Mac）：
   * `ClearRead-v1.3.1-macOS-universal.dmg`（推荐，双击后拖入「应用程序」）
   * 或 `ClearRead-v1.3.1-macOS-universal.zip`（解压后把 `ClearRead.app` 拖入「应用程序」）
2. 首次启动说明：
   * 本项目为个人开源项目，未付费购买 Apple Developer 公证证书。
   * 如果 macOS 首次启动时拦截，请在 **「系统设置 → 隐私与安全性」** 底部点击 **「仍要打开」**（或在访达中右键 `ClearRead.app` → 打开）。
3. 启动后：
   * 直接把本地 `.txt` 文件拖到屏幕上的文字区域即可开始阅读。
   * 在文字区域 **点击右键**，或点击 Mac 顶部菜单栏的 `≡` 图标，即可打开全部配置项。

---

## ⌨️ 快捷键一览

| 操作 | 快捷键 / 手势 | 说明 |
| --- | --- | --- |
| **全局老板键（隐藏 / 显示）** | `⌘ ⌥ B` | 任意软件界面全局生效（右键点菜单栏图标也可切换） |
| **全局切换鼠标穿透** | `⌘ ⌥ T` | 穿透后仍可随时按此键恢复交互 |
| **调节文字透明度** | `⌥ + 滚轮` 或 `⌘ ↑` / `⌘ ↓` | 无需打开设置面板实时微调 |
| **调节文字大小** | `⌘ + 滚轮` 或 `⌘ =` / `⌘ -` | 实时缩放字号 |
| **打开书架** | `⌘ B` | 管理已导入小说与阅读进度 |
| **打开章节目录** | `⌘ L` | 筛选章节与正/倒序切换 |
| **全文正文搜索** | `⌘ F` | 跨全书检索关键词并精准定位到行 |
| **导入 TXT** | `⌘ O` | 支持一次多选，也支持直接拖拽文件到窗口 |
| **打开设置面板** | `⌘ ,` 或 **正文区右键** | 调整透明度、字号、行/段距、框大小、配色、绑定应用 |
| **翻页 / 滚动** | 滚轮 / `Space` / `↑` `↓` / `j` `k` | 触控板平滑滚动，章末继续下滑可自动进入下一章 |
| **上一章 / 下一章** | `←` / `→` 或 `[` / `]` | 快速切换章节 |
| **快速隐藏** | `Esc` | 正文聚焦时立即隐藏；助手面板聚焦时关闭面板 |

---

## 🛠️ 从源码编译

只需系统自带的 Xcode Command Line Tools（无需安装 Xcode，无需第三方依赖）：

```bash
git clone https://github.com/liyxianren/ClearRead.git
cd ClearRead

# 编译通用版本（Apple Silicon + Intel）
./build.sh

# 编译并生成 .dmg 与 .zip 发布包（输出在 dist/ 目录）
./build.sh --package
```

编译产物位于 `build/ClearRead.app`，直接复制到 `/Applications/` 即可运行。

---

## 📁 项目结构

```text
ClearRead/
├── Sources/
│   ├── main.swift           # 应用入口、菜单栏图标、应用绑定监听与全局热键协调
│   ├── ReaderWindow.swift   # 无边框透明窗口、拖拽/8向缩放、滚轮手势与搜索精准定位
│   ├── ControlPanels.swift  # 设置弹窗（透明度/字号/行段距/框体尺寸/取色/绑定应用）
│   ├── LibraryPanel.swift   # 浮动阅读助手（书架 / 目录 / 后台全文搜索）
│   ├── NovelDocument.swift  # 多编码解码（UTF-8/GB18030/Big5/UTF-16）、分章与检索
│   ├── Settings.swift       # 本地持久化配置与书架进度管理
│   └── HotKeyManager.swift  # Carbon 全局热键封装（免辅助功能权限）
├── Resources/
│   └── Info.plist           # LSUIElement 无 Dock 图标与 .txt 文件关联配置
└── build.sh                 # 一键编译 Universal 二进制与打包 DMG/ZIP 脚本
```

---

## 📄 开源协议

本项目基于 [MIT License](LICENSE) 开源，欢迎提 Issue、PR 或 Star 支持！
