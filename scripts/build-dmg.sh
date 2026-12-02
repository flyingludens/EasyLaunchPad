#!/bin/bash
# 打包 DMG。
#
# 签名策略：没有 Apple 开发者账号，用 ad-hoc 签名（CODE_SIGN_IDENTITY=-）。
# ad-hoc 签名过不了 Gatekeeper，带隔离属性的包会被拦（提示「已损坏」或
# 「无法验证」）。所以 DMG 里必须同时提供一条不经过浏览器的安装路径：
#   1. 安装助手 install.sh（用户手动在终端跑一次，脚本负责清隔离属性）
#   2. 自动更新器替换包后自己清隔离属性（见 UpdateInstaller）
# 另外本脚本在打包后校验签名完整性，签名不完整直接失败，
# 避免把「下载后必定报已损坏」的包发出去。
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(grep MARKETING_VERSION project.yml | head -1 | awk '{print $2}')
OUT_DIR="build"
DERIVED="$OUT_DIR/DerivedData"
APP="$DERIVED/Build/Products/Release/EasyLaunchPad.app"
STAGING="$OUT_DIR/dmg"
RAW_DMG="$OUT_DIR/EasyLaunchPad-tmp.dmg"
DMG="$OUT_DIR/EasyLaunchPad-$VERSION.dmg"
VOLNAME="EasyLaunchPad"

xcodegen generate

# 固定 ad-hoc 签名：任何"看起来能用"的证书都会让用户在自己机器上无法验证，
# 反而不如明确的 ad-hoc + 安装脚本干净。
echo "使用 ad-hoc 签名（无 Apple 开发者账号）"
SIGN_ARGS=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual)

xcodebuild \
    -project EasyLaunchPad.xcodeproj \
    -scheme EasyLaunchPad \
    -configuration Release \
    -derivedDataPath "$DERIVED" \
    "${SIGN_ARGS[@]}" \
    build >/dev/null

# 签名完整性自检：不完整说明包本身有问题，发出去用户一定报「已损坏」。
if ! codesign --verify --deep --strict "$APP" 2>/dev/null; then
    echo "错误: 构建产物签名校验失败，终止打包" >&2
    codesign --verify --deep --strict --verbose=4 "$APP" >&2 || true
    exit 1
fi
echo "签名校验通过：$(codesign -dv "$APP" 2>&1 | grep -E '^Signature=' || echo 'Signature=adhoc')"

# 暂存内容
rm -rf "$STAGING"
mkdir -p "$STAGING/.background"
cp -R "$APP" "$STAGING/"
ln -s /Applications "$STAGING/Applications"

# 安装助手随 DMG 一起分发：双击 DMG 后，用户既能拖图标（会被 Gatekeeper 拦），
# 也能右键「打开终端」运行这个脚本（一步装好且清掉隔离属性）。
cp scripts/install.sh "$STAGING/安装助手.command"
chmod +x "$STAGING/安装助手.command"

# 生成安装页背景图（480x250，小于内容区 480x272，文字不会被底部裁剪）
swift scripts/make_dmg_background.swift "$STAGING/.background/install-bg.png" 480 250 >/dev/null

# 原始可写镜像（用于 Finder 定制）
rm -f "$RAW_DMG"
hdiutil create -volname "$VOLNAME" -srcfolder "$STAGING" -ov -format UDRW "$RAW_DMG" >/dev/null

# 清理残留挂载
for m in $(ls -d "/Volumes/$VOLNAME"* 2>/dev/null || true); do
    hdiutil detach -force "$m" >/dev/null 2>&1 || true
done

# 定制安装页：背景图、图标位置、窗口尺寸
CUSTOMIZED=0
if osascript -e 'tell application "Finder" to count windows' >/dev/null 2>&1; then
    MOUNT_POINT=$(hdiutil attach -readwrite -noverify -noautoopen "$RAW_DMG" 2>/dev/null | grep 'Volumes' | awk '{print $NF}' || true)
    if [ -n "$MOUNT_POINT" ]; then
        # 等待 Finder 注册新卷（attach 返回后 Finder 可能尚未识别）
        REGISTERED=0
        for i in 1 2 3 4 5; do
            if osascript -e 'tell application "Finder" to get name of every disk' 2>/dev/null | grep -q "$VOLNAME"; then
                REGISTERED=1
                break
            fi
            sleep 1
        done
        if [ "$REGISTERED" -eq 1 ]; then
            if osascript <<EOF
tell application "Finder"
  tell disk "$VOLNAME"
    open
    delay 2
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {500, 250, 980, 550}
    delay 1
    set opts to the icon view options of container window
    set icon size of opts to 88
    set background picture of opts to (POSIX file "$MOUNT_POINT/.background/install-bg.png" as alias)
    -- 三个图标按内容区（480x272）垂直居中：中心 y=136，水平等距
    set position of item "EasyLaunchPad.app" of container window to {148, 136}
    set position of item "Applications" of container window to {240, 136}
    set position of item "安装助手.command" of container window to {332, 136}
    close
  end tell
end tell
EOF
            then
                echo "安装页已定制（背景/图标/窗口尺寸）"
                CUSTOMIZED=1
            else
                echo "Finder 定制脚本失败，使用默认布局"
            fi
        else
            echo "Finder 未识别新卷，跳过安装页定制"
        fi
        sleep 1
        hdiutil detach -force "$MOUNT_POINT" >/dev/null 2>&1 || true
    fi
else
    echo "Finder 自动化权限未授予，跳过安装页定制"
fi

# 确保卷完全卸载后再转换
for i in 1 2 3 4 5; do
    if ! ls -d "/Volumes/$VOLNAME"* >/dev/null 2>&1; then break; fi
    sleep 1
    for m in $(ls -d "/Volumes/$VOLNAME"* 2>/dev/null || true); do
        hdiutil detach -force "$m" >/dev/null 2>&1 || true
    done
done

# 压缩为最终 dmg
rm -f "$DMG"
hdiutil convert -format UDZO -o "$DMG" "$RAW_DMG" >/dev/null
rm -f "$RAW_DMG"

echo "Done: $DMG"
echo "SHA-256: $(shasum -a 256 "$DMG" | awk '{print $1}')"
