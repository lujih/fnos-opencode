#!/bin/bash
# 下载上游 OpenCode 源码（tag 归档）用于构建官方 Web UI（--base=/app/opencode-fnos/）
# 用法: ./scripts/fetch-upstream-source.sh <版本,如 2.5.1> [目标目录，默认 .cache/upstream-src]
set -euo pipefail
VER="${1:?usage: $0 <version> [dest-dir]}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${2:-$ROOT/.cache/upstream-src}"
mkdir -p "$DEST"
TGZ="$DEST/opencode-${VER}.tar.gz"
if [ ! -s "$TGZ" ]; then
  echo "[source] downloading opencode v${VER} source archive"
  curl -fSL --retry 3 -o "$TGZ" "https://github.com/anomalyco/opencode/archive/refs/tags/v${VER}.tar.gz"
fi
rm -rf "$DEST/opencode-${VER}"
tar -xzf "$TGZ" -C "$DEST"
SRC="$DEST/opencode-${VER}"
[ -f "$SRC/packages/app/package.json" ] || { echo "[source] unexpected archive layout: $SRC"; exit 1; }
echo "[source] $SRC"
