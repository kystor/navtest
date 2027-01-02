#!/bin/sh
# CI 打包脚本：把已构建前端 + 后端 + 生产依赖打成 navigation 发行包。
# 用法：sh deploy/navigation/package.sh <x64|arm64> <version>
# 前置：web/dist 已构建，根目录 node_modules 已 npm ci --omit=dev。
set -eu

[ "$#" -eq 2 ] || { echo "用法：package.sh <x64|arm64> <version>" >&2; exit 2; }
ARCH="$1"
VERSION="$2"
case "$ARCH" in x64|arm64) ;; *) echo "不支持的架构：$ARCH" >&2; exit 2 ;; esac

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$ROOT"

for required in app.js config.js db.js package.json node_modules web/dist/index.html deploy/navigation/install.sh deploy/navigation/navigation.sh deploy/navigation/navigation.service; do
  [ -e "$required" ] || { echo "缺少打包输入：$required" >&2; exit 1; }
done

# 瘦身：删文档/测试/sourcemap，目标机磁盘只剩 250-410MB。
find node_modules -type f \( -name '*.md' -o -name '*.map' -o -name '*.markdown' \) -delete
find node_modules -type d \( -name test -o -name tests -o -name docs -o -name doc -o -name example -o -name examples \) -prune -exec rm -rf {} +
# sqlite3 只保留运行时 .node，删构建中间产物
if [ -d node_modules/sqlite3/build ]; then
  find node_modules/sqlite3/build -type f ! -name '*.node' -delete
  find node_modules/sqlite3/build -type d -empty -delete 2>/dev/null || true
fi
# 前端 dist 里的 sourcemap 也删
find web/dist -name '*.map' -delete

mkdir -p dist
printf '%s\n' "$VERSION" > VERSION
trap 'rm -f VERSION' EXIT INT TERM

ARCHIVE="navigation-linux-${ARCH}.tar.gz"
tar -czf "dist/$ARCHIVE" \
  app.js config.js db.js routes \
  web/dist package.json node_modules \
  deploy/navigation VERSION

echo "打包完成：dist/$ARCHIVE"
ls -lh "dist/$ARCHIVE"
sha256sum "dist/$ARCHIVE"
