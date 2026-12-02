#!/bin/bash
# EasyLaunchPad 安装脚本
#
# 两种用法：
#   1) 远程安装（不经过浏览器，因此不会带隔离属性）：
#        curl -fsSL https://raw.githubusercontent.com/flyingludens/EasyLaunchPad/main/scripts/install.sh | bash
#        curl -fsSL ... | bash -s -- --version 2.5.3
#   2) DMG 内安装助手（双击 DMG 后运行，用于清掉隔离属性）：
#        bash install.sh            # 装 DMG 里的 EasyLaunchPad.app
#        bash install.sh --uninstall
#
# 为什么必须清隔离属性：
#   本应用用 ad-hoc 签名（没有 Apple 开发者账号）。macOS 对「带隔离属性 +
#   非 Developer ID 签名」的应用一律拒绝启动，提示「已损坏」或
#   「无法验证…是否包含恶意软件」，点「打开」也无效。
#   浏览器下载的 DMG 以及从中拖出的 .app 都带隔离属性，
#   所以「双击 DMG 拖进应用程序」这条路在没有开发者账号时必然被拦。

set -euo pipefail

REPO="flyingludens/EasyLaunchPad"
APP_NAME="EasyLaunchPad.app"
INSTALL_DIR="/Applications"
VERSION=""
LOCAL_MODE=0

say() { printf '%s\n' "$*"; }
die() { printf '错误: %s\n' "$*" >&2; exit 1; }

for arg in "$@"; do
    case "$arg" in
        --version=*) VERSION="${arg#*=}" ;;
        --uninstall) LOCAL_MODE=2 ;;
        --local) LOCAL_MODE=1 ;;
    esac
done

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

# ---------- 本地模式：从 DMG / 当前目录安装 ----------
locate_local_app() {
    local script_dir
    script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || pwd)
    # 按以下顺序找 .app：
    # 1. 脚本自身所在目录 —— DMG 里安装助手与 .app 同级，最常见
    # 2. 上一级目录 —— 脚本被放在子目录里分发时
    # 3. 当前工作目录 —— 用户 cd 到 .app 所在目录后执行
    # 4. 名为 EasyLaunchPad* 的已挂载卷 —— 脚本被复制到别处执行，但仍从 DMG 安装
    #
    # 第 4 步只认卷名，不遍历全部挂载点：机器上可能残留别的 DMG 挂载，
    # 那些卷里也可能有同名 .app（旧版本），按挂载顺序取会装错版本。
    local candidates=(
        "$script_dir/$APP_NAME"
        "$script_dir/../$APP_NAME"
        "$PWD/$APP_NAME"
    )
    local m
    while IFS= read -r m; do
        [ -n "$m" ] && candidates+=("$m/$APP_NAME")
    done < <(list_mounted_roots)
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

# 列出可能装着本应用的挂载卷（只认卷名，避免取到残留的其它 DMG）。
list_mounted_roots() {
    local candidate
    for candidate in /Volumes/EasyLaunchPad*; do
        [ -d "$candidate" ] && printf '%s\n' "$candidate"
    done
}

if [ "$LOCAL_MODE" -eq 1 ] || ! command -v curl >/dev/null 2>&1; then
    SOURCE_APP=$(locate_local_app) || die "未找到 ${APP_NAME}。请在 DMG 窗口内运行，或传入 --local 并置于 .app 同级目录。"
    quit_running_app
    say "==> 安装到 $TARGET"
    rm -rf "$TARGET"
    # ditto 保留符号链接与扩展属性，cp -R 对 .app 包不可靠
    /usr/bin/ditto "$SOURCE_APP" "$TARGET"
    finish_install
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

DMG_URL=$(printf '%s' "$RELEASE_JSON" | grep -o '"browser_download_url": *"[^"]*\.dmg"' | head -1 | sed 's/.*"browser_download_url": *"\([^"]*\)"/\1/')
EXPECTED_SHA=$(printf '%s' "$RELEASE_JSON" | grep -o '"digest": *"[^"]*"' | head -1 | sed 's/.*"digest": *"sha256:\([^"]*\)"/\1/')

if [ -z "$DMG_URL" ]; then
    die "未找到 DMG 资产"
fi

say "==> 下载: $DMG_URL"
TMP_DIR=$(mktemp -d)
MOUNT="$TMP_DIR/mnt"
trap 'hdiutil detach "$MOUNT" -quiet 2>/dev/null || true; rm -rf "$TMP_DIR"' EXIT
curl -fsSL "$DMG_URL" -o "$TMP_DIR/install.dmg"

if [ -n "$EXPECTED_SHA" ]; then
    say "==> 校验 SHA-256…"
    echo "$EXPECTED_SHA  $TMP_DIR/install.dmg" | shasum -a 256 -c - >/dev/null || die "SHA-256 校验失败"
fi

say "==> 挂载并安装…"
mkdir -p "$MOUNT"
hdiutil attach -nobrowse -quiet "$TMP_DIR/install.dmg" -mountpoint "$MOUNT"

if [ ! -d "$MOUNT/$APP_NAME" ]; then
    die "DMG 中未找到 $APP_NAME"
fi

quit_running_app
rm -rf "$TARGET"
/usr/bin/ditto "$MOUNT/$APP_NAME" "$TARGET"
hdiutil detach "$MOUNT" -quiet
finish_install
