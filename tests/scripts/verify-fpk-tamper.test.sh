#!/bin/bash
# R-02 回归测试：verify-fpk.sh 必须校验 checksums.json 与 manifest md5，并拒绝被篡改/夹带成员的包。
# 用法: bash tests/scripts/verify-fpk-tamper.test.sh [--full] [signed.fpk]
#   默认使用 sign-build/ 中最新的 signed 包；--full 额外做 app.tgz 内网关篡改（较慢，约数分钟）。
# 注意：只在临时目录复制/重打包，不修改真实签名包。
# shellcheck disable=SC2012,SC2046  # 固定命名的 FPK 列表与 tar 成员展开
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FULL=0
FPK=""
for arg in "$@"; do
  case "$arg" in
    --full) FULL=1 ;;
    -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
    *) FPK="$arg" ;;
  esac
done
if [ -z "$FPK" ]; then
  FPK="$(ls -t "$ROOT"/sign-build/opencode-fnos-*-signed.fpk 2>/dev/null | head -1 || true)"
fi
[ -n "$FPK" ] && [ -f "$FPK" ] || { echo "FAIL: no signed FPK found (pass one explicitly)"; exit 2; }
FPK="$(cd "$(dirname "$FPK")" && pwd)/$(basename "$FPK")"
echo "[tamper] using $FPK"

PASS=0 FAIL=0
t() { if eval "$2"; then echo "ok   $1"; PASS=$((PASS+1)); else echo "FAIL $1"; FAIL=$((FAIL+1)); fi; }
expect_fail() { # name logfile
  local name="$1" log="$2"
  if bash "$ROOT/scripts/verify-fpk.sh" "$log.fpk" --require-signature > "$log.log" 2>&1; then
    echo "FAIL $name（篡改包仍通过）"; FAIL=$((FAIL+1))
  else
    echo "ok   $name（已拒绝：$(grep -m1 'FAIL' "$log.log" | cut -c1-110)）"; PASS=$((PASS+1))
  fi
}

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

# 对照组：原包必须通过
if bash "$ROOT/scripts/verify-fpk.sh" "$FPK" --require-signature > "$T/control.log" 2>&1; then
  echo "ok   未篡改 signed 包通过"; PASS=$((PASS+1))
else
  echo "FAIL 未篡改 signed 包未通过"; tail -5 "$T/control.log"; FAIL=$((FAIL+1))
fi

# 1) 顶层成员篡改
cp "$FPK" "$T/cmd.fpk"; mkdir "$T/cmd"; tar -xzf "$T/cmd.fpk" -C "$T/cmd"
printf '\n# tampered\n' >> "$T/cmd/cmd/config_init"
( cd "$T/cmd" && tar -czf "$T/cmd.fpk" $(ls -A) )
expect_fail "篡改 cmd/config_init" "$T/cmd"

# 2) 夹带 checksums.json 未覆盖的成员
cp "$FPK" "$T/extra.fpk"; mkdir "$T/extra"; tar -xzf "$T/extra.fpk" -C "$T/extra"
printf '#!/bin/sh\n' > "$T/extra/extra.sh"
( cd "$T/extra" && tar -czf "$T/extra.fpk" $(ls -A) )
expect_fail "夹带未覆盖成员 extra.sh" "$T/extra"

# 3) app.tgz 内网关篡改（可选，较慢）
if [ "$FULL" = 1 ]; then
  cp "$FPK" "$T/gw.fpk"; mkdir "$T/gw"; tar -xzf "$T/gw.fpk" -C "$T/gw"
  mkdir "$T/app"; tar -xzf "$T/gw/app.tgz" -C "$T/app"
  printf '\n// tampered\n' >> "$T/app/server/gateway-proxy.mjs"
  ( cd "$T/app" && tar -cf - $(ls -A) | gzip -1 > "$T/gw/app.tgz" )
  ( cd "$T/gw" && tar -czf "$T/gw.fpk" $(ls -A) )
  expect_fail "篡改 app.tgz 内 server/gateway-proxy.mjs" "$T/gw"
fi

echo "== $PASS passed, $FAIL failed =="
[ "$FAIL" = 0 ]
