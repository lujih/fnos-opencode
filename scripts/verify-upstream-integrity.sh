#!/bin/bash
# 校验 OpenCode 与上游完全一致（见 docs/UPSTREAM-INTEGRITY.md）
# 2.6.1+：UI 内置于上游二进制并由 opencode serve 提供；包内不应包含静态 UI 文件。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${1:-$ROOT/apps/opencode-fnos/app/server/opencode}"
INFO="$ROOT/docs/upstream-baseline.json"
fail(){ echo "FAIL: $*" >&2; exit 1; }

[ -x "$BIN" ] || fail "missing executable: $BIN"
[ -f "$INFO" ] || fail "missing baseline: $INFO"

read -r UPSTREAM EXPECTED_VERSION EXPECTED_SHA ARCHIVE_SHA UI_MODE <<<"$(python3 - "$INFO" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))
arch=d.get("archiveSha256","")
mode=(d.get("ui") or {}).get("mode","")
print(d["upstream"], d["binaryVersion"].split()[-1], d["binarySha256"], arch, mode)
PY
)"
[ "${#ARCHIVE_SHA}" = "64" ] || fail "baseline archiveSha256 missing/invalid"
[ "$UI_MODE" = "upstream-bundled" ] || fail "baseline ui.mode must be upstream-bundled (2.6.1+); got: '$UI_MODE'"
ACTUAL_SHA="$(sha256sum "$BIN" | awk '{print $1}')"
[ "$ACTUAL_SHA" = "$EXPECTED_SHA" ] || fail "binary sha256 mismatch: expected $EXPECTED_SHA, got $ACTUAL_SHA"
EXPECTED_VERSION="${EXPECTED_VERSION#v}"
"$BIN" --version 2>&1 | grep -q "v${EXPECTED_VERSION}" || fail "binary version does not match upstream $EXPECTED_VERSION"

BASELINE_FILE="$ROOT/apps/opencode-fnos/app/server/BASELINE"
[ -f "$BASELINE_FILE" ] || fail "missing app/server/BASELINE"
[ "$(tr -d '[:space:]' < "$BASELINE_FILE")" = "$UPSTREAM" ] || fail "BASELINE mismatch: $(cat "$BASELINE_FILE") != $UPSTREAM"

[ ! -e "$ROOT/apps/opencode-fnos/app/server/ui" ] || fail "static UI directory present under app/server; OpenCode 2.6.1 serves UI from the upstream binary"
[ ! -e "$ROOT/apps/opencode-fnos/app/server/BUILD-INFO.json" ] || fail "stale BUILD-INFO.json present"

# 忽略上游源码缓存（其自身可能带 patches/）与构建缓存；仓库自身不应有 patch/diff
PATCHES="$(find "$ROOT" \( -path "$ROOT/.git" -o -path "$ROOT/.cache" -o -path "$ROOT/node_modules" -o -path "$ROOT/sign-build/apps" \) -prune -o -type f \( -name '*.patch' -o -name '*.diff' \) -print)"
[ -z "$PATCHES" ] || fail "patch files found: $PATCHES"
EXTRA_PKGS="$(find "$ROOT/packages" -mindepth 1 -maxdepth 1 -type d ! -name 'opencode-gateway' -print 2>/dev/null || true)"
[ -z "$EXTRA_PKGS" ] || fail "unexpected upstream source copy: $EXTRA_PKGS"

echo "[integrity] OK: opencode $EXPECTED_VERSION sha256=$ACTUAL_SHA (upstream $UPSTREAM, archive ${ARCHIVE_SHA:0:8}…, UI upstream-bundled via gateway proxy)"
