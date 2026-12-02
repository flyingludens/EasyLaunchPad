# EasyLaunchPad

> 还原经典 Launchpad 的 macOS 15+ 全屏应用启动器

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![macOS](https://img.shields.io/badge/macOS-15%2B-black.svg)]()
[![Swift](https://img.shields.io/badge/Swift-5-orange.svg)]()
[![Release](https://img.shields.io/github/v/release/flyingludens/EasyLaunchPad)](https://github.com/flyingludens/EasyLaunchPad/releases)

[English](README.md) | [简体中文](README.zh-CN.md)

在 macOS 15+（Launchpad 已被移除）上重新呈现老版本 Launchpad 的完整体验：全屏网格、毛玻璃背景、分页、搜索、删除模式、全局快捷键与触控板手势。

## 目录

- [功能特性](#功能特性)
- [系统要求](#系统要求)
- [安装](#安装)
- [使用指南](#使用指南)
- [故障排查](#故障排查)
- [从源码构建](#从源码构建)
- [项目结构](#项目结构)
- [参与贡献](#参与贡献)
- [许可](#许可)

## 功能特性

- **全屏展示** — 覆盖层全屏窗口，即时呼出/关闭，无 Space 切换延迟
- **经典视觉** — 模糊壁纸背景 + 渐变暗层、多页网格、分页圆点
- **应用管理** — 自动扫描 `/Applications`、`/System/Applications`、`~/Applications`；支持手动添加、隐藏（可恢复）、移入废纸篓
- **实时搜索** — 输入即过滤，匹配高亮
- **全局快捷键** — 默认 F4 呼出/关闭，可自定义（支持冲突检测）
- **键盘导航** — 方向键移动选择、左右键切换页面、回车打开、Esc 退出
- **触控板手势** — 两指/三指滑动或滚轮切换页面（带档位防抖）、捏合关闭
- **删除模式** — 按住 Option 图标抖动 + 删除徽标
- **个性化** — 4 级图标大小、图标入场动画开关、系统应用显示开关
- **多显示器** — 按鼠标所在屏幕呼出，全屏尺寸精确

## 系统要求

| 项目 | 要求 |
| --- | --- |
| 系统 | macOS 15.0 及以上 |
| 架构 | Apple Silicon 或 Intel |

## 安装

### Homebrew（推荐）

cask 定义随源码维护在本仓库：

```bash
brew tap flyingludens/EasyLaunchPad https://github.com/flyingludens/EasyLaunchPad.git
brew install --cask easylaunchpad
```

### curl 脚本

自动下载最新版、校验 SHA-256 并安装到 `/Applications`：

```bash
curl -fsSL https://raw.githubusercontent.com/flyingludens/EasyLaunchPad/main/scripts/install.sh | bash
```

### DMG / PKG

从 [Releases](https://github.com/flyingludens/EasyLaunchPad/releases) 下载安装包：

- **DMG** — 拖入「应用程序」文件夹
- **PKG** — 双击按向导安装

按 **F4**（或自定义快捷键）呼出 Launchpad。

> 开机自启动需将应用安装在 `/Applications` 后，在 设置 → 通用 → 登录时自动启动 中开启。

## 使用指南

| 操作 | 方式 |
| --- | --- |
| 呼出 / 关闭 | F4 或自定义全局快捷键；点击菜单栏图标 |
| 打开应用 | 点击图标 / 选中后回车 |
| 切换页面 | 左右方向键 / 两指滑动 / 滚轮（带档位防抖） |
| 搜索 | 直接输入文字（无需点击搜索框）/ Cmd+F 聚焦 |
| 删除模式 | 按住 Option → 图标抖动 → 点击 × → 隐藏或移入废纸篓 |
| 右键菜单 | 右键点击图标 → 打开 / 在访达中显示 / 固定到程序坞 / 隐藏 / 移到废纸篓 |
| 关闭 | Esc / 点击空白区域 |

## 故障排查

### 「已损坏，无法打开」/「Apple 无法检查是否包含恶意软件」

这两种提示与代码无关，只取决于包上是否带**隔离属性**（`com.apple.quarantine`）。

本应用用 ad-hoc 签名（没有 Apple 开发者账号）。macOS 的 Gatekeeper 对
「带隔离属性 + 非 Developer ID 签名」的应用一律拒绝启动；签名被改动过则提示
「已损坏」。浏览器下载的 DMG、以及从 DMG 里拖出来的 `.app` 都会带隔离属性，
所以「双击 DMG 拖进应用程序」这条路在没有开发者账号时必然被拦，且点「打开」无效。

**推荐安装方式（任选其一，都会自动清掉隔离属性）**

1. **DMG 里的安装助手**：双击打开 DMG 后，右键（或按住 Control 点击）
   `安装助手.command` → 选择「打开」。它会安装到 `/Applications` 并清除隔离属性。
2. **终端一行命令**：
   ```bash
   curl -fsSL https://raw.githubusercontent.com/flyingludens/EasyLaunchPad/main/scripts/install.sh | bash
   ```
3. **Homebrew**（cask 已声明 `quarantine false`，不受影响）：
   ```bash
   brew tap flyingludens/EasyLaunchPad https://github.com/flyingludens/EasyLaunchPad
   brew install --cask easylaunchpad
   ```

**已经装好但被拦下时**

```bash
xattr -dr com.apple.quarantine /Applications/EasyLaunchPad.app
```

排查过程与实测数据见 [`docs/gatekeeper.md`](docs/gatekeeper.md)。

应用自身也会在每次成功启动后清除该属性（`QuarantineService`），
自动更新替换新包后同样会清（`UpdateInstaller`），所以只需处理第一次启动。

**为什么不换成自签名证书**：自签名证书在别人机器上不受信任，
Gatekeeper 一样拒绝，且会引入「证书过期后应用打不开」的新问题。
ad-hoc + 安装时清隔离属性是当前条件下最稳的做法。

## 从源码构建

```bash
# 生成 Xcode 项目并构建
xcodegen generate
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad build

# 运行测试
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad test

# 打包 DMG（含定制安装页面）
./scripts/build-dmg.sh

# 打包 PKG 安装包
pkgbuild --component build/DerivedData/Build/Products/Release/EasyLaunchPad.app \
  --install-location /Applications --version 0.1.0 \
  --identifier com.easylaunchpad.app build/EasyLaunchPad-0.1.0.pkg
```

## 项目结构

```text
Sources/
├── Models/        # AppItem、IconSizeLevel
├── Services/      # 应用扫描、窗口控制、热键、图标/壁纸缓存
├── Settings/      # 设置模型与持久化
└── Views/         # SwiftUI 界面
Tests/             # 单元测试
scripts/           # 打包与图标生成脚本
Casks/             # Homebrew cask 定义
```

## 参与贡献

欢迎贡献。请提交 Pull Request 或提交 Issue。

## 许可

[MIT](LICENSE) © 2026 NonchalantLudens
