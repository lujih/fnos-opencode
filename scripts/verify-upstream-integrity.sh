#!/bin/bash
# 校验 OpenCode 与上游完全一致（见 docs/UPSTREAM-INTEGRITY.md）
# 2.6.1+：UI 内置于上游二进制并由 opencode serve 提供；包内不应包含静态 UI 文件。
# 2.6.3+：基线按架构记录（x86 / arm）。
# 用法: ./scripts/verify-upstream-integrity.sh [BIN] [x86|arm]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH="${2:-x86}"
INFO="$ROOT/docs/upstream-baseline.json"
fail(){ echo "FAIL: $*" >&2; exit 1; }
check_bin_version() {
  local out
  out="$("$BIN" --version 2>&1 | tr -d '\r')" || fail "cannot execute $BIN --version"
  [ "$out" = "opencode v${EXPECTED_VERSION}" ] || fail "binary version mismatch: expected 'opencode v${EXPECTED_VERSION}', got '$out'"
}
case "$ARCH" in
  x86) DEFAULT_BIN="$ROOT/apps/opencode-fnos/app/server/opencode" ;;
  arm) DEFAULT_BIN="$ROOT/apps/opencode-fnos/app/server/opencode-arm" ;;
  *) fail "unsupported arch: $ARCH (x86|arm)" ;;
esac
BIN="${1:-$DEFAULT_BIN}"
[ -x "$BIN" ] || fail "missing executable: $BIN"
[ -f "$INFO" ] || fail "missing baseline: $INFO"

read -r UPSTREAM EXPECTED_VERSION EXPECTED_SHA ARCHIVE_SHA UI_MODE PLATFORM < <(python3 - "$INFO" "$ARCH" <<'PY'
import json,sys
d=json.load(open(sys.argv[1])); a=(d.get("architectures") or {}).get(sys.argv[2])
if not a: raise SystemExit(f"FAIL: baseline has no architecture {sys.argv[2]}")
v=(a.get("binaryVersion") or "").split()[-1]
if v.startswith("v"): v=v[1:]
print(d["upstream"], v, a["binarySha256"], a.get("archiveSha256",""), (d.get("ui") or {}).get("mode",""), a["platform"])
PY
) || fail "cannot read baseline for arch $ARCH"
[ "${#ARCHIVE_SHA}" = "64" ] || fail "baseline archiveSha256 missing/invalid for $ARCH"
[ "$UI_MODE" = "upstream-bundled" ] || fail "baseline ui.mode must be upstream-bundled (2.6.1+); got: '$UI_MODE'"
case "$ARCH" in
  x86) [ "$PLATFORM" = "x86" ] || fail "baseline x86 platform mismatch: $PLATFORM" ;;
  arm) [ "$PLATFORM" = "arm" ] || fail "baseline arm platform mismatch: $PLATFORM" ;;
esac
ACTUAL_SHA="$(sha256sum "$BIN" | awk '{print $1}')"
[ "$ACTUAL_SHA" = "$EXPECTED_SHA" ] || fail "binary sha256 mismatch ($ARCH): expected $EXPECTED_SHA, got $ACTUAL_SHA"
if [ "$ARCH" = "x86" ]; then
  check_bin_version
else
  HOST_ARCH="$(uname -m)"
  if [ "$HOST_ARCH" = "aarch64" ] || [ "$HOST_ARCH" = "arm64" ]; then
    check_bin_version
  else
    python3 - "$BIN" <<'PY' || fail "arm binary is not an AArch64 ELF executable"
import sys
b=open(sys.argv[1],"rb").read(20)
assert b[:4]==b"\x7fELF" and b[4]==2, "not 64-bit ELF"
machine=int.from_bytes(b[18:20],"little")
assert machine==183, f"ELF e_machine={machine}, expected 183 (AArch64)"
PY
    echo "[integrity] $ARCH binary verified by sha256 + ELF AArch64 on $HOST_ARCH host (not executed)"
  fi
fi

BASELINE_FILE="$ROOT/apps/opencode-fnos/app/server/BASELINE"
[ -f "$BASELINE_FILE" ] || fail "missing app/server/BASELINE"
[ "$(tr -d '[:space:]' < "$BASELINE_FILE")" = "$UPSTREAM" ] || fail "BASELINE mismatch: $(cat "$BASELINE_FILE") != $UPSTREAM"

[ ! -e "$ROOT/apps/opencode-fnos/app/server/ui" ] || fail "static UI directory present under app/server; OpenCode 2.6.1+ serves UI from the upstream binary"
[ ! -e "$ROOT/apps/opencode-fnos/app/server/BUILD-INFO.json" ] || fail "stale BUILD-INFO.json present"

# 忽略上游源码缓存与构建缓存；仓库自身不应有 patch/diff 或上游源码副本
PATCHES="$(find "$ROOT" \( -path "$ROOT/.git" -o -path "$ROOT/.cache" -o -path "$ROOT/node_modules" -o -path "$ROOT/sign-build/apps" \) -prune -o -type f \( -name '*.patch' -o -name '*.diff' \) -print)"
[ -z "$PATCHES" ] || fail "patch files found: $PATCHES"
EXTRA_PKGS="$(find "$ROOT/packages" -mindepth 1 -maxdepth 1 -type d ! -name 'opencode-gateway' -print 2>/dev/null || true)"
[ -z "$EXTRA_PKGS" ] || fail "unexpected upstream source copy: $EXTRA_PKGS"

echo "[integrity] OK: opencode $EXPECTED_VERSION ($ARCH/$PLATFORM) sha256=$ACTUAL_SHA (upstream $UPSTREAM, archive ${ARCHIVE_SHA:0:8}…, UI upstream-bundled via gateway proxy)"
