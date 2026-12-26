#!/bin/bash
# 生命周期脚本回归：install/upgrade/uninstall/stop 在沙箱中的关键行为。
# 用法: bash tests/lifecycle/lifecycle.test.sh
# shellcheck disable=SC2012,SC2016,SC2034  # eval 断言延迟展开；BK 由 eval 使用
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CMD="$ROOT/apps/opencode-fnos/cmd"
PASS=0 FAIL=0
t() { if eval "$2"; then echo "ok   $1"; PASS=$((PASS+1)); else echo "FAIL $1"; FAIL=$((FAIL+1)); fi; }
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

# --- install_init：空间预检 ---
mkdir -p "$T/i1/target"
RC=0; TRIM_APPDEST="$T/i1/target" TRIM_PKGVAR="$T/i1/data" TRIM_TEMP_LOGFILE="$T/i1/log" bash "$CMD/install_init" >/dev/null 2>&1 || RC=$?
t "install_init: 正常空间通过" '[ "$RC" -eq 0 ]'
mkdir -p "$T/i2/bin"
printf '#!/bin/sh\necho "Filesystem 1024-blocks Used Available Capacity Mounted on"\necho "fake 1000 900 100 90%% /"\n' > "$T/i2/bin/df"; chmod +x "$T/i2/bin/df"
RC=0; PATH="$T/i2/bin:$PATH" TRIM_APPDEST="$T/i2/target" TRIM_PKGVAR="$T/i2/data" TRIM_TEMP_LOGFILE="$T/i2/log" bash "$CMD/install_init" >/dev/null 2>&1 || RC=$?
t "install_init: 低空间失败" '[ "$RC" -ne 0 ] && grep -q "空间不足" "$T/i2/log"'
RC=0; TRIM_APPDEST="$T/i1/target" TRIM_PKGVAR="" TRIM_TEMP_LOGFILE="$T/i3/log" bash "$CMD/install_init" >/dev/null 2>&1 || RC=$?
t "install_init: 缺数据卷路径失败" '[ "$RC" -ne 0 ]'

# --- upgrade_callback：settings.env 写入失败 ---
mkdir -p "$T/u1/etc" "$T/u1/var" "$T/u1/app"; chmod 500 "$T/u1/etc"
RC=0; TRIM_PKGETC="$T/u1/etc" TRIM_PKGVAR="$T/u1/var" TRIM_APPDEST="$T/u1/app" TRIM_TEMP_LOGFILE="$T/u1/log" bash "$CMD/upgrade_callback" >/dev/null 2>&1 || RC=$?
if [ "$(id -u)" = 0 ]; then
  echo 'SKIP upgrade_callback: 写入失败非零退出（root 可绕过 0500 权限）'
else
  t "upgrade_callback: 写入失败非零退出" '[ "$RC" -ne 0 ]'
  t "upgrade_callback: 失败写入日志" 'grep -q "无法写入" "$T/u1/log" && grep -q "ERROR" "$T/u1/var/logs/install.log"'
fi
chmod 700 "$T/u1/etc"
mkdir -p "$T/u2/etc"; printf 'UPSTREAM_PORT=5123\n' > "$T/u2/etc/settings.env"
RC=0; TRIM_PKGETC="$T/u2/etc" TRIM_PKGVAR="$T/u2/var" TRIM_APPDEST="$T/u2/app" TRIM_TEMP_LOGFILE="$T/u2/log" bash "$CMD/upgrade_callback" >/dev/null 2>&1 || RC=$?
t "upgrade_callback: 保留已有端口" '[ "$RC" -eq 0 ] && grep -qx "UPSTREAM_PORT=5123" "$T/u2/etc/settings.env"'

# --- upgrade_init：备份 DB/etc，保留最近 2 份 ---
mkdir -p "$T/g/var/data/opencode" "$T/g/var/backups" "$T/g/etc"
printf 'db' > "$T/g/var/data/opencode/opencode.db"
printf 'UPSTREAM_PORT=4096\n' > "$T/g/etc/settings.env"
for n in 1 2 3; do mkdir -p "$T/g/var/backups/old-$n"; done
TRIM_PKGVAR="$T/g/var" TRIM_PKGETC="$T/g/etc" TRIM_APPDEST="$T/g/app" TRIM_OLD_APPVER=2.6.7 bash "$CMD/upgrade_init" >/dev/null 2>&1
BK="$(ls -1dt "$T/g/var/backups"/*2.6.7* 2>/dev/null | head -1)"
t "upgrade_init: 创建备份目录" '[ -n "$BK" ] && [ "$(stat -c %a "$BK")" = "700" ]'
t "upgrade_init: 备份 DB 与 etc" '[ -f "$BK/opencode.db" ] && [ -f "$BK/etc/settings.env" ]'
t "upgrade_init: 只保留最近 2 份" '[ "$(ls -1d "$T/g/var/backups"/* | wc -l)" = 2 ]'

# --- uninstall_callback ---
mkdir -p "$T/x/var"/{data,config,state,cache,workspace,backups,logs,settings,tmp} "$T/x/etc"
printf 'p' > "$T/x/etc/opencode.password"; printf 'UPSTREAM_PORT=1\n' > "$T/x/etc/settings.env"; printf '1' > "$T/x/var/gateway.pid"
wizard_keep_data=keep TRIM_PKGVAR="$T/x/var" TRIM_PKGETC="$T/x/etc" bash "$CMD/uninstall_callback" >/dev/null 2>&1
t "uninstall: keep 保留数据与密码" '[ -d "$T/x/var/data" ] && [ -f "$T/x/etc/opencode.password" ]'
wizard_keep_data=remove TRIM_PKGVAR="$T/x/var" TRIM_PKGETC="$T/x/etc" bash "$CMD/uninstall_callback" >/dev/null 2>&1
t "uninstall: remove 删除数据目录" '[ ! -d "$T/x/var/data" ] && [ ! -d "$T/x/var/settings" ]'
t "uninstall: remove 删除密码/设置/pid" '[ ! -f "$T/x/etc/opencode.password" ] && [ ! -f "$T/x/etc/settings.env" ] && [ ! -f "$T/x/var/gateway.pid" ]'

# --- cmd/main stop：PID 复用时不得误杀 ---
mkdir -p "$T/s/var" "$T/s/etc" "$T/s/app"
sleep 60 & SPID=$!
printf '%s\n' "$SPID" > "$T/s/var/gateway.pid"
TRIM_PKGVAR="$T/s/var" TRIM_PKGETC="$T/s/etc" TRIM_APPDEST="$T/s/app" bash "$CMD/main" stop >/dev/null 2>&1
t "main stop: 不杀非网关 PID" 'kill -0 "$SPID" 2>/dev/null'
kill "$SPID" 2>/dev/null || true; wait "$SPID" 2>/dev/null || true
t "main stop: 清理 stale pid 文件" '[ ! -f "$T/s/var/gateway.pid" ]'

echo "== $PASS passed, $FAIL failed =="
[ "$FAIL" = 0 ]
