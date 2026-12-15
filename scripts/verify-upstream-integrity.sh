#!/bin/bash
# 校验 OpenCode 与上游完全一致（见 docs/UPSTREAM-INTEGRITY.md）
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${1:-$ROOT/apps/opencode-fnos/app/server/opencode}"
INFO="$ROOT/docs/upstream-baseline.json"
fail(){ echo "FAIL: $*" >&2; exit 1; }

[ -x "$BIN" ] || fail "missing executable: $BIN"
[ -f "$INFO" ] || fail "missing baseline: $INFO"

read -r UPSTREAM EXPECTED_VERSION EXPECTED_SHA <<<"$(python3 - "$INFO" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))
print(d["upstream"], d["binaryVersion"].split()[-1], d["binarySha256"])
PY
)"
ACTUAL_SHA="$(sha256sum "$BIN" | awk '{print $1}')"
[ "$ACTUAL_SHA" = "$EXPECTED_SHA" ] || fail "binary sha256 mismatch: expected $EXPECTED_SHA, got $ACTUAL_SHA"
EXPECTED_VERSION="${EXPECTED_VERSION#v}"
"$BIN" --version 2>&1 | grep -q "v${EXPECTED_VERSION}" || fail "binary version does not match upstream $EXPECTED_VERSION"

UI_INFO="$ROOT/apps/opencode-fnos/app/server/ui/BUILD-INFO.json"
[ -f "$UI_INFO" ] || fail "missing UI BUILD-INFO.json"
python3 - "$UI_INFO" "$UPSTREAM" "$ROOT/apps/opencode-fnos/app/server/ui/index.html" <<'PY'
import json,sys,hashlib
d=json.load(open(sys.argv[1]))
assert d.get("basePath")=="/app/opencode-fnos/", f"bad basePath: {d.get('basePath')}"
assert str(d.get("upstream"))==sys.argv[2], f"bad upstream: {d.get('upstream')}"
raw=open(sys.argv[3],'rb').read()
assert b"ui-settings-bootstrap" not in raw, "settings-sync injection leaked into upstream index.html on disk"
if d.get("uiIndexSha256"):
    actual=hashlib.sha256(raw).hexdigest()
    assert actual==d["uiIndexSha256"], "UI index.html hash does not match BUILD-INFO (upstream UI modified?)"
PY

# 忽略上游源码缓存（其自身可能带 patches/）与构建缓存；仓库自身不应有 patch/diff
PATCHES="$(find "$ROOT" \( -path "$ROOT/.git" -o -path "$ROOT/.cache" -o -path "$ROOT/node_modules" -o -path "$ROOT/sign-build/apps" \) -prune -o -type f \( -name '*.patch' -o -name '*.diff' \) -print)"
[ -z "$PATCHES" ] || fail "patch files found: $PATCHES"
EXTRA_PKGS="$(find "$ROOT/packages" -mindepth 1 -maxdepth 1 -type d ! -name 'opencode-gateway' -print 2>/dev/null || true)"
[ -z "$EXTRA_PKGS" ] || fail "unexpected upstream source copy: $EXTRA_PKGS"

echo "[integrity] OK: opencode $EXPECTED_VERSION sha256=$ACTUAL_SHA (upstream $UPSTREAM, UI base /app/opencode-fnos/)"
