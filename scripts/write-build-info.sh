#!/bin/bash
# 写入 app/server/ui/BUILD-INFO.json（供 /__gateway/about 与发布审计）
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UI="${ROOT}/apps/opencode-fnos/app/server/ui"
BIN="${ROOT}/apps/opencode-fnos/app/server/opencode"
VER="${1:?usage: $0 <upstream-version>}"
mkdir -p "$UI"
BIN_SHA=$([ -f "$BIN" ] && sha256sum "$BIN" | cut -d' ' -f1 || echo "")
UI_HASH=$([ -f "$UI/index.html" ] && sha256sum "$UI/index.html" | cut -d' ' -f1 || echo "")
cat > "$UI/BUILD-INFO.json" <<JSON
{
  "upstream": "${VER}",
  "fpkVersion": "$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "${ROOT}/apps/opencode-fnos/manifest")",
  "builtAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "binarySha256": "${BIN_SHA}",
  "uiIndexSha256": "${UI_HASH}",
  "basePath": "/app/opencode-fnos/"
}
JSON
echo "[build-info] $UI/BUILD-INFO.json"
