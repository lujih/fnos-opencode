#!/bin/bash
# 获取并校验 OpenCode 官方 release 二进制（支持 x86 / arm），写入 apps/opencode-fnos/app/server/
# 用法: ./scripts/fetch-upstream.sh <版本,如 2.6.3> [all|x86|arm]
#   - 优先使用 .cache/ 中已下载的官方归档（校验 SHA256 与 docs/upstream-baseline.json 一致）
#   - 否则从 GitHub Release 下载；归档与二进制 SHA256 均须与 baseline 一致
#   - 输出: app/server/opencode (x86)、app/server/opencode-arm (arm)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VER="${1:?usage: $0 <version> [all|x86|arm]}"
TARGET="${2:-all}"
case "$TARGET" in
  all) ARCHES="x86 arm" ;;
  x86|x64-baseline) ARCHES="x86" ;;
  arm|arm64) ARCHES="arm" ;;
  *) echo "FAIL: unsupported target '$TARGET' (all|x86|arm)" >&2; exit 1 ;;
esac
BASE="$ROOT/docs/upstream-baseline.json"
read -r BASE_VER RELEASE < <(python3 - "$BASE" <<'PY'
import json,sys
d=json.load(open(sys.argv[1])); print(d["upstream"], d["release"])
PY
)
[ "$VER" = "$BASE_VER" ] || { echo "FAIL: version $VER != baseline upstream $BASE_VER (update docs/upstream-baseline.json first)" >&2; exit 1; }
# baseline 的 release 是页面地址（.../releases/tag/vX.Y.Z）；资产下载必须是
# .../releases/download/vX.Y.Z/<asset>，不能直接在页面 URL 后拼 /download。
REPO_URL="${RELEASE%%/releases/*}"
TAG="${RELEASE##*/}"
[ -n "$REPO_URL" ] && [ -n "$TAG" ] || { echo "FAIL: cannot derive download URL from baseline release '$RELEASE'" >&2; exit 1; }

TMP="$(mktemp -d)"
cleanup(){ rm -rf "$TMP"; }
trap cleanup EXIT
ok=1
for ARCH in $ARCHES; do
  read -r ASSET ARCHIVE_SHA BINARY_SHA REL PLATFORM < <(python3 - "$BASE" "$ARCH" <<'PY'
import json,sys
d=json.load(open(sys.argv[1])); a=d["architectures"][sys.argv[2]]
rel="opencode" if sys.argv[2]=="x86" else "opencode-arm"
print(a["asset"], a["archiveSha256"], a["binarySha256"], rel, a["platform"])
PY
)
  ARCHIVE="$ROOT/.cache/$ASSET"
  NEED_DOWNLOAD=1
  if [ -f "$ARCHIVE" ]; then
    CACHED_SHA="$(sha256sum "$ARCHIVE" | awk '{print $1}')"
    if [ "$CACHED_SHA" = "$ARCHIVE_SHA" ]; then
      echo "[fetch] $ARCH: using cached .cache/$ASSET"
      NEED_DOWNLOAD=0
    else
      echo "[fetch] $ARCH: cached .cache/$ASSET sha256 mismatch; re-downloading (old file kept until success)" >&2
    fi
  fi
  if [ "$NEED_DOWNLOAD" = 1 ]; then
    mkdir -p "$ROOT/.cache"
    echo "[fetch] $ARCH: downloading $ASSET"
    # Download into the per-run temp dir first: an interrupted transfer must never
    # leave a partial file in .cache that later runs mistake for a valid archive.
    curl -fSL --retry 3 --retry-delay 2 -o "$TMP/$ASSET" "$REPO_URL/releases/download/$TAG/$ASSET"
    DOWNLOADED_SHA="$(sha256sum "$TMP/$ASSET" | awk '{print $1}')"
    [ "$DOWNLOADED_SHA" = "$ARCHIVE_SHA" ] || { echo "FAIL: downloaded $ASSET sha256 mismatch: expected $ARCHIVE_SHA, got $DOWNLOADED_SHA" >&2; exit 1; }
    mv -f "$TMP/$ASSET" "$ARCHIVE"
  fi
  ACTUAL_ARCHIVE_SHA="$(sha256sum "$ARCHIVE" | awk '{print $1}')"
  [ "$ACTUAL_ARCHIVE_SHA" = "$ARCHIVE_SHA" ] || { echo "FAIL: $ASSET archive sha256 mismatch: expected $ARCHIVE_SHA, got $ACTUAL_ARCHIVE_SHA" >&2; exit 1; }
  mkdir -p "$TMP/$ARCH"
  tar -xzf "$ARCHIVE" -C "$TMP/$ARCH"
  BIN="$(find "$TMP/$ARCH" -maxdepth 3 -type f -name opencode -print -quit)"
  [ -n "$BIN" ] || { echo "FAIL: opencode binary not found in $ASSET" >&2; exit 1; }
  ACTUAL_BIN_SHA="$(sha256sum "$BIN" | awk '{print $1}')"
  [ "$ACTUAL_BIN_SHA" = "$BINARY_SHA" ] || { echo "FAIL: extracted binary sha256 mismatch for $ARCH: expected $BINARY_SHA, got $ACTUAL_BIN_SHA" >&2; exit 1; }
  OUT="$ROOT/apps/opencode-fnos/app/server/$REL"
  mkdir -p "$(dirname "$OUT")"
  cp -f "$BIN" "$OUT"; chmod +x "$OUT"
  printf '%s\n' "$VER" > "$ROOT/apps/opencode-fnos/app/server/BASELINE"
  echo "[fetch] $ARCH -> $OUT ($(stat -c%s "$OUT") bytes, baseline $PLATFORM/$VER)"
  echo "$ACTUAL_BIN_SHA  $OUT"
done
