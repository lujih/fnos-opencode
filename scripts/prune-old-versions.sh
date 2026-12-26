#!/bin/bash
# 清理非当前版本的旧产物（不再归档/备份旧版本）：
#   --unsigned  dist/*.fpk 中非当前版本的 unsigned 包
#   --signed    sign-build/*.fpk 中非当前版本的 signed 包
# 由 build-fpk.sh（unsigned）与 sign.sh（signed）在成功构建/签名后自动调用；
# 也可手动运行。版本/基线缺失或不一致时拒绝清理。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/apps/opencode-fnos"
MANIFEST="$APP/manifest"
BASELINE_FILE="$APP/app/server/BASELINE"
BASE_FILE="$ROOT/docs/upstream-baseline.json"
usage() { echo "usage: $0 [--unsigned] [--signed]"; }
MODE_UNSIGNED=0; MODE_SIGNED=0
for arg in "$@"; do
  case "$arg" in
    --unsigned) MODE_UNSIGNED=1 ;;
    --signed) MODE_SIGNED=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "FAIL: unknown argument: $arg" >&2; usage >&2; exit 2 ;;
  esac
done
[ $((MODE_UNSIGNED + MODE_SIGNED)) -gt 0 ] || { usage >&2; exit 2; }

[ -f "$ROOT/scripts/prune-old-versions.sh" ] && [ -d "$APP" ] || { echo "FAIL: prune-old-versions.sh 不在预期的仓库结构内（$ROOT）" >&2; exit 1; }
[ -f "$MANIFEST" ] || { echo "FAIL: missing $MANIFEST" >&2; exit 1; }
VER="$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$MANIFEST")"
[ -n "$VER" ] || { echo "FAIL: manifest 缺少 version（拒绝清理）" >&2; exit 1; }
UP="$(tr -d '[:space:]' < "$BASELINE_FILE" 2>/dev/null || true)"
[ -n "$UP" ] || { echo "FAIL: 缺少 $BASELINE_FILE（拒绝清理）" >&2; exit 1; }
BASE_UP="$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["upstream"])' "$BASE_FILE" 2>/dev/null || true)"
[ "$UP" = "$BASE_UP" ] || { echo "FAIL: BASELINE ($UP) != docs/upstream-baseline.json ($BASE_UP)（拒绝清理）" >&2; exit 1; }
[ "${VER%%-*}" = "$UP" ] || { echo "FAIL: manifest version $VER 与上游基线 $UP 不一致（拒绝清理）" >&2; exit 1; }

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

if [ "$MODE_UNSIGNED" = 1 ]; then
  DIR="$ROOT/dist"
  CUR_X86="opencode-fnos-x86-v${VER}-oc-${UP}-unsigned.fpk"
  CUR_ARM="opencode-fnos-arm-v${VER}-oc-${UP}-unsigned.fpk"
  if [ -d "$DIR" ]; then
    shopt -s nullglob
    for f in "$DIR"/*.fpk; do
      base="$(basename "$f")"
      case "$base" in
        "$CUR_X86"|"$CUR_ARM") echo "[prune] keep dist/$base" ;;
        *-signed.fpk) echo "[prune] keep signed in dist: dist/$base" ;;
        *) echo "[prune] rm dist/$base"; rm -f -- "$f" ;;
      esac
    done
    write_sums "$DIR"
  fi
fi

if [ "$MODE_SIGNED" = 1 ]; then
  DIR="$ROOT/sign-build"
  CUR_X86="opencode-fnos-x86-v${VER}-oc-${UP}-signed.fpk"
  CUR_ARM="opencode-fnos-arm-v${VER}-oc-${UP}-signed.fpk"
  if [ -d "$DIR" ]; then
    shopt -s nullglob
    for f in "$DIR"/*.fpk; do
      base="$(basename "$f")"
      case "$base" in
        "$CUR_X86"|"$CUR_ARM") echo "[prune] keep sign-build/$base" ;;
        *-signed.fpk) echo "[prune] rm sign-build/$base"; rm -f -- "$f" ;;
        *) echo "[prune] keep non-signed: sign-build/$base" ;;
      esac
    done
    write_sums "$DIR"
  fi
fi
