# EasyLaunchPad

[English](README.md) | [简体中文](README.zh-CN.md)

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![macOS](https://img.shields.io/badge/macOS-15%2B-black.svg)]()
[![Release](https://img.shields.io/github/v/release/flyingludens/EasyLaunchPad)](https://github.com/flyingludens/EasyLaunchPad/releases)

A full-screen app launcher for macOS that brings back the classic Launchpad grid.

[Apple removed Launchpad in macOS 26 Tahoe](https://www.macworld.com/article/2830963/macos-tahoe-apps-replaces-launchpad.html) and replaced it with an Apps view inside Spotlight, which sorts applications by system categories and offers no folders or custom arrangement. EasyLaunchPad restores the interaction it replaced: press F4, get a full-screen grid over a blurred desktop, and click to launch. It scans your application folders automatically, so there is nothing to configure after installing.

## Contents

- [Requirements](#requirements)
- [Install](#install)
- [Usage](#usage)
- [Settings](#settings)
- [Limitations](#limitations)
- [Troubleshooting](#troubleshooting)
- [Development](#development)
- [Contributing](#contributing)
- [License](#license)

## Requirements

macOS 15.0 or later, on Apple Silicon or Intel.

## Install

Pick one. All three install to `/Applications` and clear the quarantine attribute that would otherwise make Gatekeeper block the app.

**Homebrew**

```bash
brew tap flyingludens/EasyLaunchPad https://github.com/flyingludens/EasyLaunchPad
brew install --cask easylaunchpad
```

**PKG**

Download `EasyLaunchPad-x.y.z.pkg` from [Releases](https://github.com/flyingludens/EasyLaunchPad/releases) and double-click it. Running a newer package over an existing install upgrades in place; the install scripts quit the running instance and remove the old bundle first, so you never need to uninstall manually.

**Terminal**

```bash
curl -fsSL https://raw.githubusercontent.com/flyingludens/EasyLaunchPad/main/scripts/install.sh | bash
```

Verify the install:

```bash
defaults read /Applications/EasyLaunchPad.app/Contents/Info.plist CFBundleShortVersionString
```

It prints the installed version, for example `2.6.2`.

Press <kbd>F4</kbd> to open the launcher. To launch at login, open Settings → General and turn on Launch at login. That option requires the app to live in `/Applications`.

## Usage

| Action | How |
| --- | --- |
| Open or close | <kbd>F4</kbd>, your custom hotkey, or the menu bar icon |
| Launch an app | Click its icon, or select it and press <kbd>Return</kbd> |
| Move the selection | Arrow keys |
| Switch pages | <kbd>←</kbd> <kbd>→</kbd>, two-finger swipe, or scroll wheel |
| Search | Start typing, or <kbd>⌘F</kbd> to focus the field |
| Icon context menu | Right-click an icon |
| Hide or trash an app | Hold <kbd>Option</kbd> to enter delete mode, then click the × badge |
| Dismiss | <kbd>Esc</kbd> or click empty space |

Search accepts Chinese input through the system IME. Matches are highlighted in the app name.

The four-finger pinch that Mission Control uses cannot be captured by third-party apps, so page switching uses two- or three-finger swipes, or the scroll wheel.

## Settings

Four tabs, all under the menu bar icon → Settings.

| Tab | What it controls |
| --- | --- |
| General | Global hotkey, background opacity, icon size (4 levels), entry animation, system app visibility, auto-update check, launch at login |
| Gestures | Swipe page switching and pinch-to-close, each toggleable |
| App Management | Add an application by hand, and restore hidden ones |
| About | Version and build number |

Background opacity runs from fully transparent to fully opaque, and defaults to opaque. Lowering it lets the desktop show through.

## Limitations

The app is ad-hoc signed. There is no Apple Developer account behind this project, so Gatekeeper treats a freshly downloaded copy as untrusted. Every install path above removes the `com.apple.quarantine` attribute to work around this, and the app clears it again after each launch and each auto-update. If you install by dragging the app out of an archive manually, you will hit the block and need to clear the attribute yourself:

```bash
xattr -dr com.apple.quarantine /Applications/EasyLaunchPad.app
```

Auto-update replaces the bundle in place, so the app must sit somewhere writable by your user. Installed under `/Applications` by an admin user, that is the normal case. Running from a read-only volume or another user's home directory disables the update path.

The launcher does not support folders, widgets, or multiple pages of dock-like groups. It lists applications found in `/Applications`, `/System/Applications`, and `~/Applications`, plus anything you add by hand.

## Troubleshooting

**"EasyLaunchPad is damaged" or "Apple cannot check it for malicious software"**

The quarantine attribute is still present. Clear it:

```bash
xattr -dr com.apple.quarantine /Applications/EasyLaunchPad.app
```

The measurements behind this behaviour, and why a self-signed certificate does not help, are in [`docs/gatekeeper.md`](docs/gatekeeper.md).

**The hotkey does nothing**

Another app already registered it. Open Settings → General and record a different combination; the recorder reports conflicts immediately.

**Some system apps are missing**

Settings → General → Show system apps. When off, `/System/Applications` is not scanned. Calculator and similar apps can still be hidden individually with <kbd>Option</kbd>.

## Development

Requires Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen). The project targets macOS 15.0 and builds with the macOS SDK shipped in current Xcode releases.

```bash
# Generate the Xcode project
xcodegen generate

# Build
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad \
  -derivedDataPath "$HOME/Library/Caches/EasyLaunchPad/DerivedData" build

# Run the test suite
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad \
  -derivedDataPath "$HOME/Library/Caches/EasyLaunchPad/DerivedData" test

# Package the installer
./scripts/build-pkg.sh
```

Keep DerivedData outside the repository. A build product under `~/Documents` makes macOS prompt for Documents folder access on every run, since ad-hoc signing pins the TCC grant to a cdhash that changes on each build. The installed app is unaffected. See [`docs/development.md`](docs/development.md).

The test suite covers grid layout and navigation, icon hit geometry, settings persistence and migration, version parsing, hotkey formatting, and the install scripts.

```text
Sources/
├── Models/       # App items, icon sizing, layout metrics, version
├── Persistence/  # UserDefaults store
├── Services/     # App scanning, window control, hotkey, updates, quarantine
├── Settings/     # Settings model and hotkey formatting
└── Views/        # SwiftUI interface
Tests/
scripts/          # Installer and packaging
Casks/            # Homebrew cask
docs/             # Investigation notes
```

## Contributing

Open an issue for bugs and feature requests. Pull requests are welcome; run the test suite before submitting, and keep commit messages in the form `<type>(<scope>): <description>`.

## License

MIT. See [LICENSE](LICENSE). © 2026 flyingludens
