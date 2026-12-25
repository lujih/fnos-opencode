#!/bin/bash
# 修复“子代理无法停止 / 重启应用也不行”：
# 上游在重启后会把数据库里残留的 running 工具调用状态重新显示出来（时长按旧时间戳续算），
# UI 的停止与重启都不会改写这份持久化状态。本脚本：备份 DB → 停网关/上游 →
# 把残留 running 的 tool part 标记为 error → 校验无残留。任何一步不满足预期都会中止且不改 DB。
#
# 用法（Root 终端）: bash scripts/fix-stuck-subagents.sh
# 环境覆盖（仅测试）：FNOS_APP_DIR / FNOS_DATA_DIR / FNOS_BACKUP_ROOT / FNOS_SKIP_STOP=1
set -u
APP_DIR="${FNOS_APP_DIR:-/vol1/@appcenter/opencode-fnos}"
DATA_DIR="${FNOS_DATA_DIR:-/vol1/@appdata/opencode-fnos}"
BACKUP_ROOT="${FNOS_BACKUP_ROOT:-/root}"
DB="$(find "$DATA_DIR" -maxdepth 5 -name opencode.db -print -quit 2>/dev/null)"
echo "DB=${DB:-<not found>}"
[ -n "$DB" ] || { echo "没找到数据库，已中止"; exit 1; }

EXPECT_COLS="['id', 'session_id', 'message_id', 'time_created', 'time_updated', 'data']"
echo "== 修复前：残留 running 的工具调用 =="
python3 - "$DB" "$EXPECT_COLS" <<'PY'
import sqlite3,sys,json,time
con=sqlite3.connect(f"file:{sys.argv[1]}?mode=ro",uri=True); con.row_factory=sqlite3.Row
cols=[r[1] for r in con.execute("PRAGMA table_info(part)")]
if str(cols) != sys.argv[2]:
    print("part 表结构与预期不符，实际列:", cols); print("已中止，未修改数据库"); sys.exit(1)
now=int(time.time()*1000); n=0
for r in con.execute("SELECT id,session_id,data FROM part"):
    d=json.loads(r["data"]); st=d.get("state") or {}
    if d.get("type")=="tool" and st.get("status")=="running":
        start=(st.get("time") or {}).get("start") or 0
        print(r["id"], "session="+r["session_id"][:24], "tool="+str(d.get("tool")), f"已运行 {(now-start)/3600000:.1f} 小时")
        n+=1
print(f"共 {n} 条")
PY
[ $? -eq 0 ] || exit 1

BK="$BACKUP_ROOT/opencode-stuckfix-$(date +%Y%m%d%H%M%S)"; mkdir -p "$BK"
python3 - "$DB" "$BK/opencode.db.bak" <<'PY'
import sqlite3,sys
src=sqlite3.connect(f"file:{sys.argv[1]}?mode=ro",uri=True)
dst=sqlite3.connect(sys.argv[2]); src.backup(dst); dst.close(); src.close()
print("备份完成:", sys.argv[2])
PY
[ $? -eq 0 ] || { echo "备份失败，已中止，未修改数据库"; exit 1; }

if [ "${FNOS_SKIP_STOP:-0}" != "1" ]; then
  echo "== 停止网关与上游（稍后在应用中心重新启动）=="
  GW=$(pgrep -f "node $APP_DIR/server/gateway-proxy.mjs" | head -1)
  UP=$(pgrep -f "$APP_DIR/server/opencode serve" | head -1)
  echo "gateway=$GW upstream=$UP"
  [ -n "$GW" ] && kill -TERM "$GW" || true
  sleep 3
  if [ -n "$UP" ] && kill -0 "$UP" 2>/dev/null; then kill -TERM "$UP" || true; fi
  sleep 3
  if [ -n "$UP" ] && kill -0 "$UP" 2>/dev/null; then echo "上游仍在运行，已中止，未修改数据库"; exit 1; fi
  if ss -ltn 2>/dev/null | grep -q ':4096 '; then echo "4096 仍被占用，已中止，未修改数据库"; exit 1; fi
  echo "已停止"
else
  echo "== 已跳过停服（FNOS_SKIP_STOP=1）=="
fi

python3 - "$DB" "$EXPECT_COLS" <<'PY'
import sqlite3,sys,json,time
con=sqlite3.connect(sys.argv[1]); con.row_factory=sqlite3.Row
cols=[r[1] for r in con.execute("PRAGMA table_info(part)")]
if str(cols) != sys.argv[2]:
    print("part 表结构与预期不符，实际列:", cols); print("已中止，未修改数据库"); sys.exit(1)
now=int(time.time()*1000); patched=[]
try:
    con.execute("BEGIN IMMEDIATE")
    for r in con.execute("SELECT id,session_id,data FROM part").fetchall():
        d=json.loads(r["data"]); st=d.get("state") or {}
        if d.get("type")=="tool" and st.get("status")=="running":
            start=(st.get("time") or {}).get("start") or 0
            age_h=(now-start)/3600000
            st["status"]="error"
            st["error"]=f"任务长时间未完成（已运行 {age_h:.1f} 小时），为恢复会话已手动终止。"
            st.setdefault("time",{})["end"]=now
            con.execute("UPDATE part SET data=?, time_updated=? WHERE id=?",(json.dumps(d,ensure_ascii=False),now,r["id"]))
            patched.append((r["id"],d.get("tool"),round(age_h,1)))
    con.commit()
except Exception as e:
    con.rollback(); print("修复失败已回滚:",e); sys.exit(1)
con.execute("PRAGMA wal_checkpoint(TRUNCATE)")
left=0
for r in con.execute("SELECT data FROM part"):
    d=json.loads(r[0]); st=d.get("state") or {}
    if d.get("type")=="tool" and st.get("status")=="running": left+=1
print(f"已修复 {len(patched)} 条，仍 running: {left}")
for p in patched: print(" ",p)
PY
[ $? -eq 0 ] || { echo "修复失败（数据库已回滚），备份在: $BK"; exit 1; }
echo "全部完成。备份在: $BK"
echo "请到应用中心启动 Fncode for OpenCode，再打开该会话确认。"
