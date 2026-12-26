#!/bin/bash
# 为当前版本签名 FPK（支持 x86 / arm，默认两个架构均签）。
# 用法: bash sign-build/sign.sh [私钥路径] [all|x86|arm] [证书路径]
#   默认: 私钥 /root/developer.key；架构 all；证书 sign-build/developer.crt
# 产物: sign-build/opencode-fnos-{x86,arm}-v<版本>-oc-<上游版本>-signed.fpk
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
KEY="${1:-/root/developer.key}"
ARCHS="${2:-all}"
CRT="${3:-$HERE/developer.crt}"
REPO="$(cd "$HERE/.." && pwd)"
fail(){ echo "FAIL: $*" >&2; exit 1; }
case "$ARCHS" in all) ARCH_LIST="x86 arm" ;; x86|arm) ARCH_LIST="$ARCHS" ;; *) fail "不支持的架构：$ARCHS（all|x86|arm）" ;; esac

# --- 0) 先校验密钥/证书（不写任何产物）---
[ -r "$KEY" ] || fail "私钥不可读：$KEY（请在 Root 终端运行，或传入正确路径）"
[ -r "$CRT" ] || fail "证书缺失：$CRT"
[ -d "$REPO/apps/opencode-fnos" ] || fail "源应用目录不存在：$REPO/apps/opencode-fnos"
if ! DEVCHECK_OUT="$(bash "$REPO/scripts/dev-check.sh" 2>&1)"; then
  echo "--- dev-check 失败详情 ---" >&2
  grep -E '^FAIL' <<<"$DEVCHECK_OUT" >&2 || echo "$DEVCHECK_OUT" | tail -40 >&2
  fail "dev-check 失败（见上方 FAIL 行）"
fi

echo "== 校验私钥与证书是否配对 =="
CERT_PUB="$(openssl x509 -in "$CRT" -noout -pubkey 2>/dev/null || true)"
KEY_PUB="$(openssl pkey -in "$KEY" -pubout 2>/dev/null || true)"
[ -n "$CERT_PUB" ] && [ "$CERT_PUB" = "$KEY_PUB" ] || fail "私钥与证书不匹配（请确认证书是用这套 key 的 CSR 签发的）"
echo "OK: key/crt 匹配"

VER="$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$REPO/apps/opencode-fnos/manifest")"
UPVER="$(tr -d '[:space:]' < "$REPO/apps/opencode-fnos/app/server/BASELINE" 2>/dev/null || true)"
BASE_UP="$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["upstream"])' "$REPO/docs/upstream-baseline.json" 2>/dev/null || true)"
[ -n "$UPVER" ] && [ "$UPVER" = "$BASE_UP" ] || fail "BASELINE ($UPVER) 与 docs/upstream-baseline.json ($BASE_UP) 不一致"

# 可复现构建：固定 builtAt 与 staging mtime（默认取 HEAD 提交时间；git 不可用时回退当前时间）
if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
  SOURCE_DATE_EPOCH="$(git -c safe.directory="$REPO" -C "$REPO" log -1 --format=%ct 2>/dev/null || true)"
fi
if [ -n "$SOURCE_DATE_EPOCH" ]; then
  case "$SOURCE_DATE_EPOCH" in *[!0-9]*) fail "invalid SOURCE_DATE_EPOCH '$SOURCE_DATE_EPOCH'" ;; esac
  export SOURCE_DATE_EPOCH
  echo "SOURCE_DATE_EPOCH=$SOURCE_DATE_EPOCH"
else
  echo "WARN: 无法确定 SOURCE_DATE_EPOCH（git 不可用？）；builtAt 使用当前时间" >&2
fi

echo "== 校验私钥权限 =="
KEY_MODE="$(stat -c %a "$KEY" 2>/dev/null || true)"
[ -n "$KEY_MODE" ] || fail "无法读取私钥权限：$KEY"
[ $((0$KEY_MODE & 077)) -eq 0 ] || fail "私钥权限过宽（$KEY_MODE），请先 chmod 600 $KEY"
echo "OK: key mode $KEY_MODE"

TMPROOT="$(mktemp -d)"; trap 'rm -rf "$TMPROOT"' EXIT
for ARCH in $ARCH_LIST; do
  echo "== 准备 $ARCH 签名输入 =="
  STAGE="$TMPROOT/$ARCH"; mkdir -p "$STAGE"
  bash "$REPO/scripts/stage-app.sh" "$ARCH" "$STAGE/opencode-fnos" || fail "staging 失败：$ARCH"
  echo "== 签名构建 $ARCH（$VER / OpenCode $UPVER）=="
  ( cd "$STAGE" && fnpack build -d "$STAGE/opencode-fnos" --key "$KEY" --cert "$CRT" ) || fail "fnpack 签名构建失败：$ARCH"
  [ -f "$STAGE/opencode-fnos.fpk" ] || fail "fnpack 未生成产物（检查输出中的 Packing failed）：$ARCH"
  OUT="$HERE/opencode-fnos-${ARCH}-v${VER}-oc-${UPVER}-signed.fpk"
  mv -f "$STAGE/opencode-fnos.fpk" "$OUT"
  chmod 644 "$OUT"
  echo "== 产物（$ARCH）=="
  ls -la "$OUT"
  sha256sum "$OUT"
  tar -tzf "$OUT" | grep -E '^META-INF/' || echo "WARN: 包内未见 META-INF（可能未签名）"
  bash "$REPO/scripts/verify-fpk.sh" "$OUT" --require-signature || fail "签名包校验失败：$ARCH"
  echo "SIGNED_PACKAGE=$OUT"
done

# 签名成功后自动清理旧版本 signed 包（不再备份/归档旧版本）
bash "$REPO/scripts/prune-old-versions.sh" --signed || fail "清理旧版本 signed 包失败"

# 校验和随签名自动更新（裸文件名），并立即自检
( cd "$HERE" && sha256sum -- *.fpk > SHA256SUMS.txt && sha256sum -c --quiet SHA256SUMS.txt ) || fail "更新 sign-build/SHA256SUMS.txt 失败"
echo "== 已更新 sign-build/SHA256SUMS.txt =="
