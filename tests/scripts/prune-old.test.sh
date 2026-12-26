#!/bin/bash
# prune-old-versions.sh 回归：清理旧版本（unsigned/signed），不归档；缺版本/基线不一致时失败且不删除。
# 用法: bash tests/scripts/prune-old.test.sh
# shellcheck disable=SC2034  # RC 由随后的 eval 断言使用
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
VER="$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$ROOT/apps/opencode-fnos/manifest")"
UP="$(tr -d '[:space:]' < "$ROOT/apps/opencode-fnos/app/server/BASELINE")"
PASS=0 FAIL=0
t() { if eval "$2"; then echo "ok   $1"; PASS=$((PASS+1)); else echo "FAIL $1"; FAIL=$((FAIL+1)); fi; }
count() { ls "$1"/*.fpk 2>/dev/null | wc -l; }

sandbox() {
  local d="$1"
  mkdir -p "$d/scripts" "$d/docs" "$d/apps/opencode-fnos/app/server" "$d/dist" "$d/sign-build"
  cp "$ROOT/scripts/prune-old-versions.sh" "$d/scripts/"
  cp "$ROOT/apps/opencode-fnos/manifest" "$d/apps/opencode-fnos/"
  cp "$ROOT/apps/opencode-fnos/app/server/BASELINE" "$d/apps/opencode-fnos/app/server/"
  cp "$ROOT/docs/upstream-baseline.json" "$d/docs/"
  local f
  for f in "opencode-fnos-x86-v${VER}-oc-${UP}-unsigned.fpk" "opencode-fnos-arm-v${VER}-oc-${UP}-unsigned.fpk" "opencode-fnos-x86-v2.6.6-oc-2.6.6-unsigned.fpk" "opencode-fnos-arm-v2.6.6-oc-2.6.6-unsigned.fpk"; do echo x > "$d/dist/$f"; done
  for f in "opencode-fnos-x86-v${VER}-oc-${UP}-signed.fpk" "opencode-fnos-arm-v${VER}-oc-${UP}-signed.fpk" "opencode-fnos-x86-v2.6.6-oc-2.6.6-signed.fpk" "opencode-fnos-arm-v2.6.6-oc-2.6.6-signed.fpk"; do echo x > "$d/sign-build/$f"; done
}

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

# A) --unsigned：保留当前版本，删除旧 unsigned，signed 不动
sandbox "$T/a"
bash "$T/a/scripts/prune-old-versions.sh" --unsigned >/dev/null
t "--unsigned 保留当前 unsigned" '[ "$(count "$T/a/dist")" = 2 ]'
t "--unsigned 删除旧 unsigned" '[ ! -e "$T/a/dist/opencode-fnos-x86-v2.6.6-oc-2.6.6-unsigned.fpk" ] && [ ! -e "$T/a/dist/opencode-fnos-arm-v2.6.6-oc-2.6.6-unsigned.fpk" ]'
t "--unsigned 不动 signed" '[ "$(count "$T/a/sign-build")" = 4 ]'
t "dist 校验和可自检" '( cd "$T/a/dist" && sha256sum -c --quiet SHA256SUMS.txt )'

# B) --signed：保留当前版本，删除旧 signed，unsigned 不动
sandbox "$T/b"
bash "$T/b/scripts/prune-old-versions.sh" --signed >/dev/null
t "--signed 保留当前 signed" '[ "$(count "$T/b/sign-build")" = 2 ]'
t "--signed 删除旧 signed" '[ ! -e "$T/b/sign-build/opencode-fnos-x86-v2.6.6-oc-2.6.6-signed.fpk" ] && [ ! -e "$T/b/sign-build/opencode-fnos-arm-v2.6.6-oc-2.6.6-signed.fpk" ]'
t "--signed 不动 unsigned" '[ "$(count "$T/b/dist")" = 4 ]'
t "sign-build 校验和可自检" '( cd "$T/b/sign-build" && sha256sum -c --quiet SHA256SUMS.txt )'

# C) 缺 version：失败且不删除
sandbox "$T/c"
grep -v '^version' "$ROOT/apps/opencode-fnos/manifest" > "$T/c/apps/opencode-fnos/manifest"
RC=0; bash "$T/c/scripts/prune-old-versions.sh" --unsigned --signed >/dev/null 2>&1 || RC=$?
t "缺 version 时失败" '[ "$RC" -ne 0 ]'
t "缺 version 时不删除" '[ "$(count "$T/c/dist")" = 4 ] && [ "$(count "$T/c/sign-build")" = 4 ]'

# D) baseline 不一致：失败且不删除
sandbox "$T/d"
python3 - "$T/d/docs/upstream-baseline.json" <<'PY'
import json,sys
p=sys.argv[1]; d=json.load(open(p)); d["upstream"]="0.0.0"; json.dump(d,open(p,"w"))
PY
RC=0; bash "$T/d/scripts/prune-old-versions.sh" --signed >/dev/null 2>&1 || RC=$?
t "baseline 不一致时失败" '[ "$RC" -ne 0 ]'
t "baseline 不一致时不删除" '[ "$(count "$T/d/sign-build")" = 4 ]'

# E) 无参数：usage 非零
RC=0; bash "$T/a/scripts/prune-old-versions.sh" >/dev/null 2>&1 || RC=$?
t "无参数返回非零" '[ "$RC" -ne 0 ]'

echo "== $PASS passed, $FAIL failed =="
[ "$FAIL" = 0 ]
