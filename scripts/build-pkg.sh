#!/bin/bash
# 打包 PKG（本项目唯一的发布格式）。
#
# 签名前提：没有 Apple 开发者账号，应用本体用 ad-hoc 签名。
# PKG 自身无法 ad-hoc 签名（pkgbuild --sign - 报 Could not find appropriate
# signing identity），未签名的 PKG 被 Gatekeeper 判为 no usable signature。
# 因此 PKG 走「用户从 Release 手动下载 → 双击安装」的路径，
# 由 preinstall / postinstall 负责处理覆盖安装与隔离属性。
#
# 两个脚本的分工：
#   preinstall  — 退出运行中的实例，整个删掉旧 bundle
#   postinstall — 清隔离属性，校验签名完整性
#
# preinstall 里删旧包是必需的，不是保险措施：
# Installer 按 BOM 覆盖文件，而 BOM 只描述新包内容，
# 旧版本独有的文件会残留，导致签名失效（sealed resource missing），
# 应用装完直接打不开。
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(grep MARKETING_VERSION project.yml | head -1 | awk '{print $2}')
BUILD=$(grep CURRENT_PROJECT_VERSION project.yml | head -1 | awk '{print $2}')
# 构建产物放在 ~/Library/Caches 下，不放仓库内的 build/。
# 仓库通常位于 ~/Documents 内，而 macOS 把「文稿」视为受保护目录：
# 调试构建从那里运行时，系统会弹出「想访问文稿文件夹中的文件」授权框，
# 而且 ad-hoc 签名的 designated requirement 只有 cdhash，
# 每次重新构建 cdhash 都变，TCC 的旧授权对不上，于是每次都要重新点一遍。
DERIVED="$HOME/Library/Caches/EasyLaunchPad/DerivedData"
APP="$DERIVED/Build/Products/Release/EasyLaunchPad.app"
PKG="build/EasyLaunchPad-$VERSION.pkg"
SCRIPTS="scripts/pkg"

xcodegen generate

echo "使用 ad-hoc 签名（无 Apple 开发者账号）"
xcodebuild \
    -project EasyLaunchPad.xcodeproj \
    -scheme EasyLaunchPad \
    -configuration Release \
    -derivedDataPath "$DERIVED" \
    CODE_SIGN_IDENTITY=- \
    CODE_SIGN_STYLE=Manual \
    build >/dev/null

if ! codesign --verify --deep --strict "$APP" 2>/dev/null; then
    echo "错误: 构建产物签名校验失败，终止打包" >&2
    exit 1
fi
echo "签名校验通过"

# 两个脚本缺一个都不能出包：少了 preinstall 覆盖安装会残留旧文件，
# 少了 postinstall 装完会被 Gatekeeper 拦。
for script in preinstall postinstall; do
    if [ ! -x "$SCRIPTS/$script" ]; then
        echo "错误: 缺少可执行的 $SCRIPTS/$script" >&2
        exit 1
    fi
done

rm -f "$PKG"
pkgbuild \
    --component "$APP" \
    --install-location /Applications \
    --scripts "$SCRIPTS" \
    --version "$VERSION" \
    --identifier com.easylaunchpad.app \
    "$PKG" >/dev/null

# 自检：确认两个脚本真的进了包。
# 只检查本地文件存在是不够的——参数写错时 pkgbuild 会静默只带一个脚本。
EXPANDED=$(mktemp -d)
trap 'rm -rf "$EXPANDED"' EXIT
pkgutil --expand "$PKG" "$EXPANDED/expanded"
for script in preinstall postinstall; do
    if [ ! -f "$EXPANDED/expanded/Scripts/$script" ]; then
        echo "错误: 包内缺少 $script 脚本，覆盖安装会出问题" >&2
        exit 1
    fi
done
echo "包内脚本校验通过（preinstall + postinstall）"

echo ""
echo "Done: $PKG"
echo "版本: $VERSION ($BUILD)"
echo "大小: $(du -h "$PKG" | awk '{print $1}')"
echo "SHA-256: $(shasum -a 256 "$PKG" | awk '{print $1}')"
