#!/bin/bash
# EasyLaunchPad 安装脚本
#
# 两种用法：
#   1) 远程安装（下载 Release 里的 PKG，用 installer 安装，需要管理员密码）：
#        curl -fsSL https://raw.githubusercontent.com/flyingludens/EasyLaunchPad/main/scripts/install.sh | bash
#        curl -fsSL ... | bash -s -- --version 2.6.1
#   2) 本地安装（已有 .app 或 .pkg 时）：
#        bash install.sh --local        # 装同级目录的 EasyLaunchPad.app
#        bash install.sh --pkg X.pkg    # 装指定的 pkg
#        bash install.sh --uninstall
#
# 为什么必须清隔离属性：
#   本应用用 ad-hoc 签名（没有 Apple 开发者账号）。macOS 对「带隔离属性 +
#   非 Developer ID 签名」的应用一律拒绝启动，提示「已损坏」或
#   「无法验证…是否包含恶意软件」，点「打开」也无效。
#   PKG 的 postinstall 会负责清除；本地 .app 模式由本脚本清除。

set -euo pipefail

REPO="flyingludens/EasyLaunchPad"
APP_NAME="EasyLaunchPad.app"
INSTALL_DIR="/Applications"
VERSION=""
LOCAL_MODE=0

say() { printf '%s\n' "$*"; }
die() { printf '错误: %s\n' "$*" >&2; exit 1; }

PKG_PATH=""
for arg in "$@"; do
    case "$arg" in
        --version=*) VERSION="${arg#*=}" ;;
        --uninstall) LOCAL_MODE=2 ;;
        --local) LOCAL_MODE=1 ;;
        --pkg=*) PKG_PATH="${arg#*=}" ;;
    esac
done
if [ -z "$PKG_PATH" ]; then
    prev=""
    for arg in "$@"; do
        if [ "$prev" = "--pkg" ]; then PKG_PATH="$arg"; fi
        prev="$arg"
    done
fi

ARGS=("$@")
for i in "${!ARGS[@]}"; do
    if [ "${ARGS[$i]}" = "--version" ] && [ $((i + 1)) -lt ${#ARGS[@]} ]; then
        VERSION="${ARGS[$((i + 1))]}"
    fi
done

TARGET="$INSTALL_DIR/$APP_NAME"

# ---------- 卸载 ----------
if [ "$LOCAL_MODE" -eq 2 ]; then
    if [ -d "$TARGET" ]; then
        rm -rf "$TARGET"
        say "已删除 $TARGET"
    else
        say "$TARGET 不存在，无需删除"
    fi
    say "用户配置保留在 ~/Library/Preferences/com.easylaunchpad.app.plist。"
    exit 0
fi

# ---------- 收尾：统一在这里清隔离属性并校验 ----------
finish_install() {
    # 关键一步：清掉隔离属性。不清则 Gatekeeper 拦截，提示「已损坏」。
    xattr -dr com.apple.quarantine "$TARGET" 2>/dev/null || true
    if codesign --verify --strict "$TARGET" 2>/dev/null; then
        say "==> 签名校验通过"
    else
        say "警告: 签名校验未通过，安装包可能在下载中损坏，请重新下载。"
    fi
    # 报告装上去的版本。装错包（例如取到别的挂载卷里的旧版本）时，
    # 这里能立刻看出来，而不是等用户启动后发现版本没变。
    local installed
    installed=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" \
        "$TARGET/Contents/Info.plist" 2>/dev/null || true)
    [ -n "$installed" ] && say "==> 已安装版本 $installed"
    say "==> 完成。按 F4 呼出 EasyLaunchPad。"
    if [ -t 0 ] && [ -z "${ELP_NO_LAUNCH:-}" ]; then
        open "$TARGET"
    fi
}

quit_running_app() {
    if pgrep -x "EasyLaunchPad" >/dev/null 2>&1; then
        say "==> 退出正在运行的 EasyLaunchPad"
        osascript -e 'tell application "EasyLaunchPad" to quit' >/dev/null 2>&1 || true
        sleep 1
        pkill -x "EasyLaunchPad" >/dev/null 2>&1 || true
    fi
}

# ---------- 本地模式：安装同级目录的 .app ----------
# 只找脚本所在目录、上一级、当前目录。不再扫描挂载卷：
# 发布格式已统一为 PKG，没有 DMG 需要从挂载点取包，
# 而扫描挂载点反而可能取到残留卷里的旧版本。
locate_local_app() {
    local script_dir
    script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || pwd)
    local candidates=(
        "$script_dir/$APP_NAME"
        "$script_dir/../$APP_NAME"
        "$PWD/$APP_NAME"
    )
    for candidate in "${candidates[@]}"; do
        if is_our_app "$candidate"; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    return 1
}

# 校验候选 .app 确实是本应用，避免装到同名但不相关的包。
is_our_app() {
    local path="$1"
    [ -d "$path" ] || return 1
    local plist="$path/Contents/Info.plist"
    [ -f "$plist" ] || return 1
    local id
    id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$plist" 2>/dev/null) || return 1
    [ "$id" = "com.easylaunchpad.app" ]
}

if [ "$LOCAL_MODE" -eq 1 ] || ! command -v curl >/dev/null 2>&1; then
    SOURCE_APP=$(locate_local_app) || die "未找到 ${APP_NAME}。请用 --pkg 指定安装包，或把 .app 放在脚本同级目录。"
    quit_running_app
    say "==> 安装到 $TARGET"
    rm -rf "$TARGET"
    # ditto 保留符号链接与扩展属性，cp -R 对 .app 包不可靠
    /usr/bin/ditto "$SOURCE_APP" "$TARGET"
    finish_install
    exit 0
fi

# ---------- 直接安装指定 PKG ----------
install_pkg() {
    local pkg="$1"
    [ -f "$pkg" ] || die "找不到 PKG: $pkg"
    # 用 installer 而不是解包复制：PKG 的 preinstall 会退出旧实例并清掉旧包，
    # postinstall 会清隔离属性并校验签名。绕过 installer 就绕过了这些保障。
    say "==> 安装 $pkg（需要管理员密码）"
    sudo /usr/sbin/installer -pkg "$pkg" -target /
    finish_install
}

if [ -n "$PKG_PATH" ]; then
    install_pkg "$PKG_PATH"
    exit 0
fi

# ---------- 远程模式 ----------
say "==> 获取 EasyLaunchPad 版本信息…"
if [ -n "$VERSION" ]; then
    API="https://api.github.com/repos/$REPO/releases/tags/v$VERSION"
else
    API="https://api.github.com/repos/$REPO/releases/latest"
fi

RELEASE_JSON=$(curl -fsSL "$API" || { echo "错误: 无法获取 release 信息（版本 ${VERSION}）"; exit 1; })

PKG_URL=$(printf '%s' "$RELEASE_JSON" | grep -o '"browser_download_url": *"[^"]*\.pkg"' | head -1 | sed 's/.*"browser_download_url": *"\([^"]*\)"/\1/')
EXPECTED_SHA=$(printf '%s' "$RELEASE_JSON" | grep -o '"digest": *"[^"]*"' | head -1 | sed 's/.*"digest": *"sha256:\([^"]*\)"/\1/')

if [ -z "$PKG_URL" ]; then
    die "未找到 PKG 资产"
fi

say "==> 下载: $PKG_URL"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
curl -fsSL "$PKG_URL" -o "$TMP_DIR/install.pkg"

if [ -n "$EXPECTED_SHA" ]; then
    say "==> 校验 SHA-256…"
    echo "$EXPECTED_SHA  $TMP_DIR/install.pkg" | shasum -a 256 -c - >/dev/null || die "SHA-256 校验失败"
fi

install_pkg "$TMP_DIR/install.pkg"
