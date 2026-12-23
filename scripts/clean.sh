#!/bin/bash
# 安全清理：
#   默认              只清理 sign-build 的临时文件与 dist 中非当前版本的 unsigned 包；signed 包一律保留。
#   --prune-signed    把非当前版本的 signed 包移入 sign-build/archive/（需交互确认；非交互环境用 --yes）。
#   --all             额外删除仓库内可重建的 app/server 二进制/生成物（可用 fetch-upstream.sh 重新获取）。
# 用法: ./scripts/clean.sh [--prune-signed [--yes]] [--all]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/apps/opencode-fnos"
MANIFEST="$APP/manifest"
BASELINE_FILE="$APP/app/server/BASELINE"
ARCHIVE="$ROOT/sign-build/archive"

usage() { sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; }

# --- 删除前必须确认版本信息，任何一项不明确都拒绝清理 ---
[ -f "$ROOT/scripts/clean.sh" ] && [ -d "$APP" ] || { echo "FAIL: clean.sh 不在预期的仓库结构内（$ROOT）" >&2; exit 1; }
[ -f "$MANIFEST" ] || { echo "FAIL: missing $MANIFEST" >&2; exit 1; }
VER="$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$MANIFEST")"
[ -n "$VER" ] || { echo "FAIL: manifest 缺少 version（拒绝清理）" >&2; exit 1; }
UP="$(tr -d '[:space:]' < "$BASELINE_FILE" 2>/dev/null || true)"
[ -n "$UP" ] || { echo "FAIL: 缺少 $BASELINE_FILE（拒绝清理）" >&2; exit 1; }
BASE_UP="$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["upstream"])' "$ROOT/docs/upstream-baseline.json" 2>/dev/null || true)"
[ "$UP" = "$BASE_UP" ] || { echo "FAIL: BASELINE ($UP) != docs/upstream-baseline.json ($BASE_UP)（拒绝清理）" >&2; exit 1; }
[ "${VER%%-*}" = "$UP" ] || { echo "FAIL: manifest version $VER 与上游基线 $UP 不一致（拒绝清理）" >&2; exit 1; }
echo "[clean] version=$VER upstream=$UP"

PRUNE_SIGNED=0; YES=0; ALL=0
while [ $# -gt 0 ]; do
  case "$1" in
    --prune-signed) PRUNE_SIGNED=1 ;;
    --yes|-y) YES=1 ;;
    --all) ALL=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "FAIL: unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
[ "$YES" = 0 ] || [ "$PRUNE_SIGNED" = 1 ] || { echo "FAIL: --yes 只能与 --prune-signed 一起使用" >&2; exit 2; }

shopt -s nullglob
CUR_X86_U="opencode-fnos-x86-v${VER}-oc-${UP}-unsigned.fpk"
CUR_ARM_U="opencode-fnos-arm-v${VER}-oc-${UP}-unsigned.fpk"
CUR_X86_S="opencode-fnos-x86-v${VER}-oc-${UP}-signed.fpk"
CUR_ARM_S="opencode-fnos-arm-v${VER}-oc-${UP}-signed.fpk"

# --- sign-build：默认只删临时文件；历史 signed 包受保护 ---
PRUNE_LIST=()
for f in "$ROOT"/sign-build/*.fpk; do
  base="$(basename "$f")"
  case "$base" in
    "$CUR_X86_S"|"$CUR_ARM_S") ;;
    *) PRUNE_LIST+=("$f") ;;
  esac
done
for f in "$ROOT"/sign-build/.opencode-fnos.fpk-*; do
  echo "[clean] rm sign-build/$(basename "$f")"
  rm -f -- "$f"
done
if [ ${#PRUNE_LIST[@]} -gt 0 ]; then
  if [ "$PRUNE_SIGNED" = 0 ]; then
    echo "[clean] protected signed packages (kept; use --prune-signed to archive):"
    printf '  %s\n' "${PRUNE_LIST[@]##*/}"
  else
    if [ "$YES" = 0 ]; then
      [ -t 0 ] || { echo "FAIL: --prune-signed 在非交互环境需要 --yes（拒绝清理）" >&2; exit 2; }
      echo "[clean] 将移入 sign-build/archive/："
      printf '  %s\n' "${PRUNE_LIST[@]##*/}"
      read -r -p "确认？[y/N] " ans || ans=""
      case "$ans" in y|Y|yes|YES) ;; *) echo "[clean] 已取消"; exit 1 ;; esac
    fi
    mkdir -p "$ARCHIVE"
    for f in "${PRUNE_LIST[@]}"; do
      dest="$ARCHIVE/$(basename "$f")"
      [ ! -e "$dest" ] || { echo "FAIL: 归档目标已存在：$dest（拒绝覆盖）" >&2; exit 1; }
      echo "[clean] archive sign-build/$(basename "$f")"
      mv -- "$f" "$ARCHIVE/"
    done
  fi
fi

# --- dist：只删非当前版本的 unsigned；signed 永不默认删除 ---
for f in "$ROOT"/dist/*.fpk; do
  base="$(basename "$f")"
  case "$base" in
    "$CUR_X86_U"|"$CUR_ARM_U") ;;
    *-signed.fpk) echo "[clean] keep signed: dist/$base" ;;
    *) echo "[clean] rm dist/$base"; rm -f -- "$f" ;;
  esac
done

if [ "$ALL" = 1 ]; then
  rm -rf -- "$APP/app/server/opencode" "$APP/app/server/opencode-arm" \
         "$APP/app/server/ui" "$APP/app/server/BUILD-INFO.json" \
         "$APP/app/server/gateway-proxy.mjs" "$APP/app/server/UPSTREAM-INFO.json" \
         "$ROOT/sign-build/apps"
  echo "[clean] removed repo app/server binaries/generated files and legacy sign-build/apps"
fi

# --- 校验和：每次清理后重写并自检（裸文件名，便于下载后 sha256sum -c）---
write_sums() {
  local dir="$1"
  [ -d "$dir" ] || return 0
  ( cd "$dir"
    shopt -s nullglob
    local files=( *.fpk )
    if [ ${#files[@]} -gt 0 ]; then
      sha256sum -- "${files[@]}" > SHA256SUMS.txt
      sha256sum -c --quiet SHA256SUMS.txt
    else
      rm -f SHA256SUMS.txt
    fi )
}
write_sums "$ROOT/dist"
write_sums "$ROOT/sign-build"
write_sums "$ARCHIVE"
echo "[clean] done"
