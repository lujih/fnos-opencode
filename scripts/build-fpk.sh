#!/bin/bash
# 组装并打包 FPK（本地/CI 内测：--nosign；上架需使用 sign-build/sign.sh 签名）
# OpenCode 2.6.1+ Web UI（Rune）内置于上游二进制并由 opencode serve 提供，网关按前缀反代；
# 包内不构建/不包含静态 UI。2.1.0+ 支持 x86 与 arm（ARM64）分架构打包。
# 用法: ./scripts/build-fpk.sh [--arch x86|arm|all]   （默认 all）
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/apps/opencode-fnos"
ARCH_ARG="${ARCH:-all}"
while [ $# -gt 0 ]; do
  case "$1" in
    --arch) ARCH_ARG="${2:-}"; shift 2 ;;
    --arch=*) ARCH_ARG="${1#*=}"; shift ;;
    -h|--help) echo "usage: $0 [--arch x86|arm|all]"; exit 0 ;;
    *) echo "FAIL: unknown argument: $1" >&2; exit 1 ;;
  esac
done
case "$ARCH_ARG" in
  all) ARCH_LIST="x86 arm" ;;
  x86|arm) ARCH_LIST="$ARCH_ARG" ;;
  *) echo "FAIL: unsupported --arch '$ARCH_ARG' (x86|arm|all)" >&2; exit 1 ;;
esac
VERSION="$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$APP/manifest")"
BASE_UPSTREAM="$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["upstream"])' "$ROOT/docs/upstream-baseline.json")"
if [ -n "${UPSTREAM:-}" ]; then
  [ "$UPSTREAM" = "$BASE_UPSTREAM" ] || { echo "FAIL: UPSTREAM $UPSTREAM != baseline upstream $BASE_UPSTREAM (BASELINE not modified)" >&2; exit 1; }
  printf '%s\n' "$UPSTREAM" > "$APP/app/server/BASELINE"
fi
UPSTREAM_VER="$(tr -d '[:space:]' < "$APP/app/server/BASELINE" 2>/dev/null || true)"
[ -n "$UPSTREAM_VER" ] || { echo "FAIL: missing apps/opencode-fnos/app/server/BASELINE" >&2; exit 1; }
[ "$UPSTREAM_VER" = "$BASE_UPSTREAM" ] || { echo "FAIL: BASELINE $UPSTREAM_VER != baseline upstream $BASE_UPSTREAM" >&2; exit 1; }
# 可复现构建：固定 builtAt 与 staging mtime（默认取 HEAD 提交时间；git 不可用时回退当前时间）
if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
  SOURCE_DATE_EPOCH="$(git -c safe.directory="$ROOT" -C "$ROOT" log -1 --format=%ct 2>/dev/null || true)"
fi
if [ -n "$SOURCE_DATE_EPOCH" ]; then
  case "$SOURCE_DATE_EPOCH" in *[!0-9]*) echo "FAIL: invalid SOURCE_DATE_EPOCH '$SOURCE_DATE_EPOCH'" >&2; exit 1 ;; esac
  export SOURCE_DATE_EPOCH
fi
echo "[build] SOURCE_DATE_EPOCH=$SOURCE_DATE_EPOCH"
cd "$ROOT"
if ! DEVCHECK_OUT="$("$ROOT/scripts/dev-check.sh" 2>&1)"; then
  echo "[build] dev-check failed:" >&2
  grep -E '^FAIL' <<<"$DEVCHECK_OUT" >&2 || echo "$DEVCHECK_OUT" | tail -40 >&2
  exit 1
fi
mkdir -p "$ROOT/dist"
TMPROOT="$(mktemp -d)"; trap 'rm -rf "$TMPROOT"' EXIT
for ARCH in $ARCH_LIST; do
  STAGE="$TMPROOT/$ARCH"
  mkdir -p "$STAGE"
  "$ROOT/scripts/stage-app.sh" "$ARCH" "$STAGE/opencode-fnos"
  ( cd "$STAGE" && fnpack build -d "$STAGE/opencode-fnos" --nosign )
  [ -f "$STAGE/opencode-fnos.fpk" ] || { echo "[build] fnpack did not produce output for $ARCH"; exit 1; }
  NAME="opencode-fnos-${ARCH}-v${VERSION}-oc-${UPSTREAM_VER}-unsigned.fpk"
  mv -f "$STAGE/opencode-fnos.fpk" "$ROOT/dist/$NAME"
  chmod 644 "$ROOT/dist/$NAME"
  "$ROOT/scripts/verify-fpk.sh" "$ROOT/dist/$NAME"
  echo "[build] done: dist/$NAME"
done

# 构建成功后自动清理旧版本 unsigned 包（不再备份/归档旧版本）
"$ROOT/scripts/prune-old-versions.sh" --unsigned

# 校验和随构建自动更新（裸文件名），并立即自检
( cd "$ROOT/dist" && sha256sum -- *.fpk > SHA256SUMS.txt && sha256sum -c --quiet SHA256SUMS.txt )
echo "[build] updated dist/SHA256SUMS.txt"
