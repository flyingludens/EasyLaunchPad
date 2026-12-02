# EasyLaunchPad

[English](README.md) | [简体中文](README.zh-CN.md)

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![macOS](https://img.shields.io/badge/macOS-15%2B-black.svg)]()
[![Release](https://img.shields.io/github/v/release/flyingludens/EasyLaunchPad)](https://github.com/flyingludens/EasyLaunchPad/releases)

还原经典 Launchpad 网格的 macOS 全屏应用启动器。

[Apple 在 macOS 26 Tahoe 中移除了 Launchpad](https://www.macworld.com/article/2830963/macos-tahoe-apps-replaces-launchpad.html)，替换成 Spotlight 里的「Apps」视图——按系统分类排列，不支持文件夹，也不能自己摆放。EasyLaunchPad 把它替掉的那个交互还原回来：按 F4 弹出全屏网格，桌面作模糊背景，点图标即启动。安装后自动扫描应用目录，不需要任何配置。

## 目录

- [环境要求](#环境要求)
- [安装](#安装)
- [使用](#使用)
- [设置](#设置)
- [已知限制](#已知限制)
- [故障排查](#故障排查)
- [开发](#开发)
- [参与贡献](#参与贡献)
- [许可证](#许可证)

## 环境要求

macOS 15.0 或更高版本，Apple Silicon 或 Intel。

## 安装

三种方式任选一种。都会装到 `/Applications`，并清除会让 Gatekeeper 拦截应用的隔离属性。

**Homebrew**

```bash
brew tap flyingludens/EasyLaunchPad https://github.com/flyingludens/EasyLaunchPad
brew install --cask easylaunchpad
```

**PKG**

从 [Releases](https://github.com/flyingludens/EasyLaunchPad/releases) 下载 `EasyLaunchPad-x.y.z.pkg` 后双击。在已安装旧版本的机器上直接运行新包即完成覆盖升级；安装脚本会先退出运行中的实例并删掉旧 bundle，不需要手动卸载。

**终端**

```bash
curl -fsSL https://raw.githubusercontent.com/flyingludens/EasyLaunchPad/main/scripts/install.sh | bash
```

验证安装：

```bash
defaults read /Applications/EasyLaunchPad.app/Contents/Info.plist CFBundleShortVersionString
```

会输出已安装的版本号，例如 `2.6.2`。

按 <kbd>F4</kbd> 呼出启动器。需要开机自启时，打开 设置 → 通用，开启「登录时自动启动」。该选项要求应用位于 `/Applications`。

## 使用

| 操作 | 方式 |
| --- | --- |
| 呼出或关闭 | <kbd>F4</kbd>、自定义快捷键，或点击菜单栏图标 |
| 启动应用 | 点击图标，或选中后按 <kbd>Return</kbd> |
| 移动选中项 | 方向键 |
| 切换页面 | <kbd>←</kbd> <kbd>→</kbd>、两指滑动，或滚轮 |
| 搜索 | 直接输入，或按 <kbd>⌘F</kbd> 聚焦输入框 |
| 图标右键菜单 | 右键点击图标 |
| 隐藏或删除应用 | 按住 <kbd>Option</kbd> 进入删除模式，再点 × 徽标 |
| 关闭 | <kbd>Esc</kbd>，或点击空白区域 |

搜索支持系统输入法输入中文，命中片段会在应用名中高亮。

Mission Control 占用的四指缩合手势无法被第三方应用捕获，所以翻页使用两指或三指滑动，或滚轮。

## 设置

四个标签页，入口在菜单栏图标 → 设置。

| 标签页 | 控制项 |
| --- | --- |
| 通用 | 全局快捷键、背景不透明度、图标大小（4 级）、入场动画、显示系统应用、自动检查更新、登录时自动启动 |
| 手势 | 滑动切换页面与捏合关闭，各自独立开关 |
| 应用管理 | 手动添加应用，恢复已隐藏的应用 |
| 关于 | 版本号与构建号 |

背景不透明度从完全透明到完全不透明，默认完全不透明。调低后桌面会逐渐透出。

## 已知限制

应用使用 ad-hoc 签名。本项目没有 Apple 开发者账号，因此 Gatekeeper 会把刚下载的副本视为不可信。上面每种安装方式都会清除 `com.apple.quarantine` 属性来绕过这一限制，应用在每次启动和每次自动更新后也会再清一次。如果手动从压缩包里把应用拖出来，就会撞上拦截，需要自己清除：

```bash
xattr -dr com.apple.quarantine /Applications/EasyLaunchPad.app
```

自动更新会原地替换 bundle，所以应用必须位于当前用户可写的位置。以管理员用户装到 `/Applications` 属于正常情况；从只读卷或他人主目录运行会禁用更新路径。

启动器不支持文件夹、小组件，也不支持多个分组页。它列出 `/Applications`、`/System/Applications` 和 `~/Applications` 里找到的应用，加上手动添加的那些。

## 故障排查

**「已损坏，无法打开」或「Apple 无法验证是否包含恶意软件」**

隔离属性还在。清除它：

```bash
xattr -dr com.apple.quarantine /Applications/EasyLaunchPad.app
```

这一行为背后的实测数据，以及为什么自签名证书解决不了问题，见 [`docs/gatekeeper.md`](docs/gatekeeper.md)。

**按快捷键没有反应**

已被其他应用占用。打开 设置 → 通用 重新录制一个组合；录制器会立即提示冲突。

**部分系统应用不显示**

设置 → 通用 → 显示系统应用。关闭时不会扫描 `/System/Applications`。计算器这类应用仍可按住 <kbd>Option</kbd> 单独隐藏。

## 开发

需要 Xcode 与 [XcodeGen](https://github.com/yonaskolb/XcodeGen)。项目部署目标是 macOS 15.0，用当前 Xcode 附带的 macOS SDK 构建。

```bash
# 生成 Xcode 工程
xcodegen generate

# 构建
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad \
  -derivedDataPath "$HOME/Library/Caches/EasyLaunchPad/DerivedData" build

# 运行测试
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad \
  -derivedDataPath "$HOME/Library/Caches/EasyLaunchPad/DerivedData" test

# 打包安装包
./scripts/build-pkg.sh
```

构建产物要放在仓库之外。仓库位于 `~/Documents` 时，放在仓库里的构建产物每次运行都会让 macOS 弹出「访问文稿文件夹」授权框——ad-hoc 签名把 TCC 授权绑在 cdhash 上，而 cdhash 每次构建都会变。安装后的正式版本不受影响。详见 [`docs/development.md`](docs/development.md)。

测试覆盖网格布局与导航、图标命中几何、设置持久化与迁移、版本解析、快捷键格式化，以及安装脚本。

```text
Sources/
├── Models/       # 应用条目、图标尺寸、布局度量、版本号
├── Persistence/  # UserDefaults 存储
├── Services/     # 应用扫描、窗口控制、快捷键、更新、隔离属性
├── Settings/     # 设置模型与快捷键格式化
└── Views/        # SwiftUI 界面
Tests/
scripts/          # 安装与打包
Casks/            # Homebrew cask
docs/             # 排查记录
```

## 参与贡献

Bug 与功能建议请提 issue。欢迎 PR；提交前请跑一遍测试，提交信息保持 `<type>(<scope>): <description>` 的形式。

## 许可证

MIT。见 [LICENSE](LICENSE)。© 2026 flyingludens
