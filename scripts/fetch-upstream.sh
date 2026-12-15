#!/bin/bash
# 下载并校验 opencode release，解压到 apps/opencode-fnos/app/server/opencode
# 用法: ./scripts/fetch-upstream.sh <版本,如 2.5.1> [x64-baseline|arm64]
set -euo pipefail
VER="${1:?usage: $0 <version> [x64-baseline|arm64]}"
TARGET="${2:-x64-baseline}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${ROOT}/apps/opencode-fnos/app/server/opencode"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
BASE="https://github.com/anomalyco/opencode/releases/download/v${VER}"
ASSET="opencode-linux-${TARGET}.tar.gz"
echo "[fetch] downloading ${ASSET}"
curl -fSL --retry 3 -o "$TMP/${ASSET}" "${BASE}/${ASSET}"
curl -fSL --retry 3 -o "$TMP/SHA256SUMS" "${BASE}/SHA256SUMS"
(cd "$TMP" && grep " ${ASSET}$" SHA256SUMS | sha256sum -c -)
tar -xzf "$TMP/${ASSET}" -C "$TMP"
BIN="$(find "$TMP" -maxdepth 3 -type f -name opencode | head -1)"
[ -n "$BIN" ] || { echo "[fetch] opencode binary not found in archive"; exit 1; }
mkdir -p "$(dirname "$OUT")"
cp -f "$BIN" "$OUT"
chmod +x "$OUT"
mkdir -p "${ROOT}/apps/opencode-fnos/app/server"
printf '%s\n' "$VER" > "${ROOT}/apps/opencode-fnos/app/server/BASELINE"
echo "[fetch] $(stat -c%s "$OUT") bytes -> $OUT (baseline $VER)"
sha256sum "$OUT"
