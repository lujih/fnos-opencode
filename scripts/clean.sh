#!/bin/bash
# 安全清理：只保留当前版本的 unsigned/signed 包（x86/arm），清理临时签名文件与仓库重复构建产物
# 用法: ./scripts/clean.sh [--all]   --all 同时删除仓库内 app/server 的二进制/生成物（可用 fetch-upstream.sh 重新获取）
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VER="$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$ROOT/apps/opencode-fnos/manifest")"
UP="$(tr -d '[:space:]' < "$ROOT/apps/opencode-fnos/app/server/BASELINE" 2>/dev/null || true)"
[ -n "$UP" ] || { echo "FAIL: missing apps/opencode-fnos/app/server/BASELINE (refusing to guess the current version)" >&2; exit 1; }
echo "[clean] version=$VER upstream=$UP"
for f in "$ROOT"/dist/*.fpk; do
  [ -e "$f" ] || continue
  base="$(basename "$f")"
  case "$base" in
    "opencode-fnos-x86-v${VER}-oc-${UP}-unsigned.fpk"|"opencode-fnos-arm-v${VER}-oc-${UP}-unsigned.fpk") ;;
    *) echo "[clean] rm dist/$base"; rm -f "$f" ;;
  esac
done
for f in "$ROOT"/sign-build/*.fpk "$ROOT"/sign-build/.opencode-fnos.fpk-*; do
  [ -e "$f" ] || continue
  base="$(basename "$f")"
  case "$base" in
    "opencode-fnos-x86-v${VER}-oc-${UP}-signed.fpk"|"opencode-fnos-arm-v${VER}-oc-${UP}-signed.fpk") ;;
    *) echo "[clean] rm sign-build/$base"; rm -f "$f" ;;
  esac
done
if [ "${1:-}" = "--all" ]; then
  rm -rf "$ROOT/apps/opencode-fnos/app/server/opencode" "$ROOT/apps/opencode-fnos/app/server/opencode-arm" \
         "$ROOT/apps/opencode-fnos/app/server/ui" "$ROOT/apps/opencode-fnos/app/server/BUILD-INFO.json" \
         "$ROOT/apps/opencode-fnos/app/server/gateway-proxy.mjs" "$ROOT/apps/opencode-fnos/app/server/UPSTREAM-INFO.json" \
         "$ROOT/sign-build/apps"
  echo "[clean] removed repo app/server binaries/generated files and legacy sign-build/apps"
fi
( cd "$ROOT/dist" && ls *.fpk >/dev/null 2>&1 && sha256sum *.fpk > SHA256SUMS.txt ) || true
( cd "$ROOT/sign-build" && ls *.fpk >/dev/null 2>&1 && sha256sum *.fpk > SHA256SUMS.txt ) || true
echo "[clean] done"
