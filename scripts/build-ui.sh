#!/bin/bash
# 从 pinned 上游 tag 构建 Web UI（--base=/app/opencode-fnos/）
# 用法: ./scripts/build-ui.sh <upstream版本> [源码目录]
# 需要: Bun 1.4.4；源码目录默认 .cache/upstream-src/opencode-<版本>（先跑 scripts/fetch-upstream-source.sh）
set -euo pipefail
VER="${1:?usage: $0 <upstream-version> [source-dir]}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${2:-$ROOT/.cache/upstream-src/opencode-${VER}}"
[ -f "$SRC/packages/app/package.json" ] || { echo "[ui] source not found: $SRC (run scripts/fetch-upstream-source.sh $VER)"; exit 1; }
NPM_REGISTRY="${NPM_REGISTRY:-https://registry.npmmirror.com}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUN="${BUN_BIN:-$(command -v bun || true)}"
[ -n "$BUN" ] || { echo "bun not found; set BUN_BIN"; exit 1; }
cd "$SRC"
git log -1 --oneline | head -1
"$BUN" install --ignore-scripts --registry "$NPM_REGISTRY"
cd packages/app
VITE_OPENCODE_VERSION="$VER" "$BUN" run build --base=/app/opencode-fnos/
DEST="${ROOT}/apps/opencode-fnos/app/server/ui"
rm -rf "$DEST"; mkdir -p "$(dirname "$DEST")"; cp -a dist "$DEST"
echo "[ui] built $(du -sh "$DEST" | cut -f1) -> $DEST"
grep -o 'src="[^"]*"' "$DEST/index.html" | head -3
