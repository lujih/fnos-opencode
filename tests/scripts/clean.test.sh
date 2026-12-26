#!/bin/bash
# R-01 回归测试：clean.sh 不得默认删除 signed 包；版本信息缺失必须失败；--prune-signed 只删除非当前版本。
# 用法: bash tests/scripts/clean.test.sh
# shellcheck disable=SC2012,SC2016,SC2034  # 固定命名产物；eval 断言延迟展开；RC 由 eval 使用
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
VER="$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$ROOT/apps/opencode-fnos/manifest")"
UP="$(tr -d '[:space:]' < "$ROOT/apps/opencode-fnos/app/server/BASELINE")"
PASS=0 FAIL=0
t() { if eval "$2"; then echo "ok   $1"; PASS=$((PASS+1)); else echo "FAIL $1"; FAIL=$((FAIL+1)); fi; }

sandbox() {
  local d="$1"
  mkdir -p "$d/scripts" "$d/docs" "$d/apps/opencode-fnos/app/server" "$d/dist" "$d/sign-build"
  cp "$ROOT/scripts/clean.sh" "$d/scripts/"
  cp "$ROOT/apps/opencode-fnos/manifest" "$d/apps/opencode-fnos/"
  cp "$ROOT/apps/opencode-fnos/app/server/BASELINE" "$d/apps/opencode-fnos/app/server/"
  cp "$ROOT/docs/upstream-baseline.json" "$d/docs/"
  local f
  for f in "opencode-fnos-x86-v${VER}-oc-${UP}-unsigned.fpk" "opencode-fnos-arm-v${VER}-oc-${UP}-unsigned.fpk" "opencode-fnos-x86-v2.6.6-oc-2.6.6-unsigned.fpk"; do echo x > "$d/dist/$f"; done
  for f in "opencode-fnos-x86-v2.6.5-oc-2.6.5-signed.fpk" "opencode-fnos-arm-v2.6.6-oc-2.6.6-signed.fpk" "opencode-fnos-x86-v${VER}-oc-${UP}-signed.fpk" "opencode-fnos-arm-v${VER}-oc-${UP}-signed.fpk"; do echo x > "$d/sign-build/$f"; done
}
count() { ls "$1"/*.fpk 2>/dev/null | wc -l; }

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

# A) 默认：signed 全保留，旧 unsigned 清理，校验和重写
sandbox "$T/a"
bash "$T/a/scripts/clean.sh" >/dev/null
t "默认保留全部 signed" '[ "$(count "$T/a/sign-build")" = 4 ]'
t "默认删除旧 unsigned" '[ ! -e "$T/a/dist/opencode-fnos-x86-v2.6.6-oc-2.6.6-unsigned.fpk" ]'
t "默认保留当前 unsigned" "[ -e \"$T/a/dist/opencode-fnos-x86-v${VER}-oc-${UP}-unsigned.fpk\" ]"
t "默认重写并可自检 SHA256SUMS" '( cd "$T/a/sign-build" && sha256sum -c --quiet SHA256SUMS.txt )'

# B) manifest 缺 version：必须非零退出且不删除任何包
sandbox "$T/b"
grep -v '^version' "$ROOT/apps/opencode-fnos/manifest" > "$T/b/apps/opencode-fnos/manifest"
RC=0; bash "$T/b/scripts/clean.sh" >/dev/null 2>&1 || RC=$?
t "缺 version 时失败" '[ "$RC" -ne 0 ]'
t "缺 version 时不删除" '[ "$(count "$T/b/dist")" = 3 ] && [ "$(count "$T/b/sign-build")" = 4 ]'

# C) --prune-signed --yes：非当前 signed 被删除（不归档），当前版本保留
sandbox "$T/c"
bash "$T/c/scripts/clean.sh" --prune-signed --yes >/dev/null
t "--prune-signed 保留当前 signed" '[ "$(count "$T/c/sign-build")" = 2 ]'
t "--prune-signed 删除非当前 signed" '[ ! -e "$T/c/sign-build/opencode-fnos-x86-v2.6.5-oc-2.6.5-signed.fpk" ] && [ ! -e "$T/c/sign-build/opencode-fnos-arm-v2.6.6-oc-2.6.6-signed.fpk" ]'
t "清理后校验和可自检" '( cd "$T/c/sign-build" && sha256sum -c --quiet SHA256SUMS.txt )'

# D) --prune-signed 非交互且无 --yes：失败且不删除任何包
sandbox "$T/d"
RC=0; bash "$T/d/scripts/clean.sh" --prune-signed < /dev/null >/dev/null 2>&1 || RC=$?
t "无 --yes 非交互失败" '[ "$RC" -ne 0 ]'
t "失败时不删除任何包" '[ "$(count "$T/d/dist")" = 3 ] && [ "$(count "$T/d/sign-build")" = 4 ]'

# E) upstream-baseline 不一致：必须失败且不删除
sandbox "$T/e"
python3 - "$T/e/docs/upstream-baseline.json" <<'PY'
import json,sys
p=sys.argv[1]; d=json.load(open(p)); d["upstream"]="0.0.0"; json.dump(d,open(p,"w"))
PY
RC=0; bash "$T/e/scripts/clean.sh" >/dev/null 2>&1 || RC=$?
t "baseline 不一致时失败" '[ "$RC" -ne 0 ]'
t "baseline 不一致时不删除" '[ "$(count "$T/e/sign-build")" = 4 ]'

echo "== $PASS passed, $FAIL failed =="
[ "$FAIL" = 0 ]
