#!/bin/bash
# 打包 PKG。
#
# 与 build-dmg.sh 同样的签名前提：没有 Apple 开发者账号，用 ad-hoc 签名。
# PKG 特有的问题是它自身的签名：pkgbuild 不接受 ad-hoc（-），
# 未签名的 PKG 会被 Gatekeeper 拒绝（spctl 报 "no usable signature"）。
# 因此 PKG 只适合作为「已确认来源」的分发方式（例如 Homebrew、内部部署），
# 面向普通用户的主推路径是 DMG + 安装助手或 curl 脚本。
#
# 无论哪种方式，装出来的 .app 都必须清掉隔离属性，否则启动会被拦。
# 这里用 postinstall 脚本在安装完成后清除。
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(grep MARKETING_VERSION project.yml | head -1 | awk '{print $2}')
DERIVED="build/DerivedData"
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

# postinstall 清隔离属性：从浏览器下载的 PKG 带隔离属性，
# 装出来的 .app 会继承，不清则每次启动都被 Gatekeeper 拒绝。
if [ ! -x "$SCRIPTS/postinstall" ]; then
    echo "错误: 缺少 $SCRIPTS/postinstall" >&2
    exit 1
fi

rm -f "$PKG"
pkgbuild \
    --component "$APP" \
    --install-location /Applications \
    --scripts "$SCRIPTS" \
    --version "$VERSION" \
    --identifier com.easylaunchpad.app \
    "$PKG" >/dev/null

echo "Done: $PKG"
echo "SHA-256: $(shasum -a 256 "$PKG" | awk '{print $1}')"
echo ""
echo "注意: PKG 未签名，Gatekeeper 会拒绝（pkgbuild 不支持 ad-hoc 签名）。"
echo "     面向普通用户请用 DMG + 安装助手，或 curl 安装脚本。"
