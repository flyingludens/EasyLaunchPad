# EasyLaunchPad

> Classic Launchpad-style full-screen app launcher for macOS 15+

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![macOS](https://img.shields.io/badge/macOS-15%2B-black.svg)]()
[![Swift](https://img.shields.io/badge/Swift-5-orange.svg)]()
[![Release](https://img.shields.io/github/v/release/flyingludens/EasyLaunchPad)](https://github.com/flyingludens/EasyLaunchPad/releases)

[English](README.md) | [简体中文](README.zh-CN.md)

A full-screen app launcher that recreates the classic Launchpad experience — full-screen grid, frosted-glass background, pagination, search, delete mode, global hotkey and trackpad gestures.

## Table of Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Usage](#usage)
- [Troubleshooting](#troubleshooting)
- [Build from Source](#build-from-source)
- [Project Structure](#project-structure)
- [Contributing](#contributing)
- [License](#license)

## Features

- **Full-screen presentation** — instant overlay window, no Space-switching delay
- **Classic visuals** — blurred wallpaper + gradient dimming, multi-page grid, page dots
- **App management** — auto-scans `/Applications`, `/System/Applications`, `~/Applications`; manual add, hide (restorable), move to Trash
- **Live search** — type to filter instantly with match highlighting
- **Global hotkey** — F4 by default, customizable with conflict detection
- **Keyboard navigation** — arrow keys, left/right to switch pages, Return to open, Esc to dismiss
- **Trackpad gestures** — two/three-finger swipe or scroll wheel page switching (debounced), pinch to close
- **Delete mode** — hold Option to jiggle icons with delete badges
- **Customization** — 4 icon size levels, icon entry animation toggle, system apps toggle
- **Multi-display** — opens on the screen under the mouse cursor with exact full-screen sizing

## Requirements

| Requirement | Version |
| --- | --- |
| macOS | 15.0 or later |
| Architecture | Apple Silicon or Intel |

## Installation

### Homebrew (recommended)

The cask definition lives in this repository:

```bash
brew tap flyingludens/EasyLaunchPad https://github.com/flyingludens/EasyLaunchPad.git
brew install --cask easylaunchpad
```

### curl script

Downloads the latest release, verifies SHA-256 and installs to `/Applications`:

```bash
curl -fsSL https://raw.githubusercontent.com/flyingludens/EasyLaunchPad/main/scripts/install.sh | bash
```

### PKG

Download `EasyLaunchPad-x.y.z.pkg` from the [Releases](https://github.com/flyingludens/EasyLaunchPad/releases) page and double-click it.

**Upgrades in place**: when an older version is already installed, just run the new
package. The install scripts quit the running instance, remove the old bundle and
install the new one — no manual uninstall needed.

Press **F4** (or your custom hotkey) to open the launcher.

> Auto-launch at login requires the app to be installed in `/Applications`, then enable Settings → General → Launch at login.

## Usage

| Action | How |
| --- | --- |
| Open / Close | F4 or custom global hotkey; click the menu bar icon |
| Open an app | Click the icon / select and press Return |
| Switch pages | Left/Right arrows / two-finger swipe / scroll wheel (debounced) |
| Search | Just type (no need to click the field) / Cmd+F to focus |
| Delete mode | Hold Option → icons jiggle → click × → Hide or Move to Trash |
| Context menu | Right-click an icon → Open / Show in Finder / Pin to Dock / Hide / Move to Trash |
| Dismiss | Esc / click on empty space |

## Troubleshooting

### "Apple cannot verify EasyLaunchPad is free of malware"

The app is **ad-hoc signed** (no Apple Developer account). Gatekeeper refuses to launch an app
that is both quarantined and not Developer ID signed — that is what produces
**"EasyLaunchPad is damaged"** or **"Apple cannot check it for malicious software"**.
The message depends only on the `com.apple.quarantine` attribute, not on the code.
PKGs downloaded by a browser carry that attribute, and the installed app inherits it.
so "drag the icon into Applications" always fails without a Developer ID.

**Install with one of these instead — each strips the quarantine attribute:**

1. **PKG installer**: download the `.pkg` from Releases and double-click it. Its
   `postinstall` script clears the attribute once the files are in place and verifies
   the signature.
2. **One terminal command**:
   ```bash
   curl -fsSL https://raw.githubusercontent.com/flyingludens/EasyLaunchPad/main/scripts/install.sh | bash
   ```
3. **Homebrew** (the cask declares `quarantine false`, so it is unaffected):
   ```bash
   brew tap flyingludens/EasyLaunchPad https://github.com/flyingludens/EasyLaunchPad
   brew install --cask easylaunchpad
   ```

**Already installed and blocked?**

```bash
xattr -dr com.apple.quarantine /Applications/EasyLaunchPad.app
```

See [`docs/gatekeeper.md`](docs/gatekeeper.md) for the investigation log and measurements.

The app also clears the attribute itself after every successful launch (`QuarantineService`),
and after replacing its bundle during an auto-update (`UpdateInstaller`), so only the very
first launch needs this.

**Why not a self-signed certificate?** A self-signed cert is not trusted on anyone else's
machine, so Gatekeeper still refuses — and it adds a new failure mode when the certificate
expires. Ad-hoc signing plus stripping quarantine at install time is the most robust option
without a paid developer account.

## Build from Source

```bash
# Generate the Xcode project and build
xcodegen generate
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad build

# Run tests
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad test

# Package the PKG (the only release format, includes preinstall/postinstall)
./scripts/build-pkg.sh

# Package the PKG installer
pkgbuild --component build/DerivedData/Build/Products/Release/EasyLaunchPad.app \
  --install-location /Applications --version 0.1.0 \
  --identifier com.easylaunchpad.app build/EasyLaunchPad-0.1.0.pkg
```

## Project Structure

```text
Sources/
├── Models/        # AppItem, IconSizeLevel
├── Services/      # App scanning, window control, hotkey, icon/wallpaper caches
├── Settings/      # Settings model and persistence
└── Views/         # SwiftUI interface
Tests/             # Unit tests
scripts/           # Packaging and icon generation scripts
Casks/             # Homebrew cask definition
```

## Contributing

Contributions are welcome. Please submit a pull request or open an issue.

## License

[MIT](LICENSE) © 2026 flyingludens
