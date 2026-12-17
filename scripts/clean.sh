#!/bin/bash
# 安全清理：只保留当前版本包，清理临时签名文件与仓库内重复构建产物（不删 sign-build/apps 签名输入、不删 /tmp 其他应用目录；2.6.1 起无静态 UI）
# 用法: ./scripts/clean.sh [--all]   --all 同时删除仓库内 app/server 的二进制（可随时从 sign-build 引导）
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VER="$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$ROOT/apps/opencode-fnos/manifest")"
UP="$(cat "$ROOT/apps/opencode-fnos/app/server/BASELINE" 2>/dev/null || echo 2.6.1)"
echo "[clean] version=$VER upstream=$UP"
# dist: keep current unsigned only
for f in "$ROOT"/dist/*.fpk; do
  [ -e "$f" ] || continue
  base="$(basename "$f")"
  case "$base" in
    "opencode-fnos-x86-v${VER}-oc-${UP}-unsigned.fpk") ;;
    *) echo "[clean] rm dist/$base"; rm -f "$f" ;;
  esac
done
# sign-build: keep current signed only + temp files
for f in "$ROOT"/sign-build/*.fpk "$ROOT"/sign-build/.opencode-fnos.fpk-*; do
  [ -e "$f" ] || continue
  base="$(basename "$f")"
  case "$base" in
    "opencode-fnos-x86-v${VER}-oc-${UP}-signed.fpk") ;;
    *) echo "[clean] rm sign-build/$base"; rm -f "$f" ;;
  esac
done
# repo duplicate build artifacts
if [ "${1:-}" = "--all" ]; then
  rm -rf "$ROOT/apps/opencode-fnos/app/server/opencode" "$ROOT/apps/opencode-fnos/app/server/ui" "$ROOT/apps/opencode-fnos/app/server/BUILD-INFO.json"
  echo "[clean] removed repo app/server artifacts (build-fpk will bootstrap from sign-build)"
fi
# refresh hashes (only existing current packages)
( cd "$ROOT/dist" && ls *.fpk >/dev/null 2>&1 && sha256sum *.fpk > SHA256SUMS.txt ) || true
( cd "$ROOT/sign-build" && ls *.fpk >/dev/null 2>&1 && sha256sum *.fpk > SHA256SUMS.txt ) || true
echo "[clean] done"
