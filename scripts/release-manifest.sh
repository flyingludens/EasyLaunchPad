#!/bin/bash
# 生成应用内更新用的发布清单 build/latest.json。
#
# 为什么需要它：GitHub REST API 未认证限流 60 次/小时且按出口 IP 计数，
# 走系统代理时额度与同一出口上的所有人共享，检查更新会长期 403。
# Release 的普通下载端点不受这条限流约束，于是把「最新版本 + 校验值」
# 放进一个随 Release 上传的小文件，应用优先读它。
#
# 必须在 build-pkg.sh 之后运行：清单里的 SHA-256 取自刚打出来的 PKG。
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(grep MARKETING_VERSION project.yml | head -1 | awk '{print $2}')
PKG="build/EasyLaunchPad-$VERSION.pkg"

if [ ! -f "$PKG" ]; then
    echo "错误: 未找到 $PKG，先运行 ./scripts/build-pkg.sh" >&2
    exit 1
fi

SHA=$(shasum -a 256 "$PKG" | awk '{print $1}')
MANIFEST="build/latest.json"

printf '{"tag":"v%s","package":"%s","sha256":"%s"}\n' \
    "$VERSION" "$(basename "$PKG")" "$SHA" > "$MANIFEST"

echo "已生成 $MANIFEST"
cat "$MANIFEST"
