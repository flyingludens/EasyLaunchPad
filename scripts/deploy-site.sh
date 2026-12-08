#!/bin/bash
# 把下载站（Cloudflare Pages 项目 easylaunchpad）更新到 project.yml 里的当前版本。
#
# 为什么要有这个脚本：站点是直传部署（项目没有 Git 连接），
# 版本号写死在 index.html 的下载链接里。发布新版时最容易漏的两件事是
# 「忘了改 index.html」和「忘了把新 DMG 放进 site/downloads」——
# 两者都会让页面挂着 404 的下载链接，所以在这里先检查再部署。
#
# 站点目录固定在 site/：
#   site/index.html      页面（版本号与下载链接在这里）
#   site/css, site/js    样式与交互（兑换码只存 SHA-256 哈希）
#   site/downloads/      当前版本的安装包，不入库，部署时整体上传。
# 只保留当前版本：旧安装包在发布新版时删掉，站点上不留历史包
# （下载页只指向当前版本，旧直链跟着失效，这是有意为之）。
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(grep MARKETING_VERSION project.yml | head -1 | awk '{print $2}')
PKG="build/EasyLaunchPad-$VERSION.dmg"
SITE="site"
DMG="$SITE/downloads/EasyLaunchPad-$VERSION.dmg"

if [ ! -f "$SITE/index.html" ]; then
    echo "错误: 缺少 $SITE/index.html" >&2
    exit 1
fi

if ! grep -q "downloads/EasyLaunchPad-$VERSION.dmg" "$SITE/index.html"; then
    echo "错误: index.html 的下载链接还没更新到 $VERSION" >&2
    echo "      需要把 href 与按钮文案改成 EasyLaunchPad-$VERSION" >&2
    exit 1
fi

# 旧版本的包删掉，避免站点越堆越大
find "$SITE/downloads" -maxdepth 1 -name 'EasyLaunchPad-*.dmg' ! -name "EasyLaunchPad-$VERSION.dmg" -print -delete

if [ ! -f "$DMG" ]; then
    if [ -f "$PKG" ]; then
        cp "$PKG" "$DMG"
        echo "已从 $PKG 复制安装包到 $DMG"
    else
        echo "错误: 既没有 $DMG 也没有 $PKG，先跑 ./scripts/build-pkg.sh 与 DMG 打包" >&2
        exit 1
    fi
fi

echo "部署版本: $VERSION"
echo "安装包: $DMG ($(shasum -a 256 "$DMG" | awk '{print $1}'))"

wrangler pages deploy "$SITE" \
    --project-name easylaunchpad \
    --branch main \
    --commit-dirty=true
