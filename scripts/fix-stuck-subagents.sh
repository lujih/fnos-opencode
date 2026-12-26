#!/bin/bash
# 修复“子代理无法停止 / 重启应用也不行”（OpenCode 2.6.7 实际布局）：
# 后台子代理任务记录在 job 表（status=running），工具调用状态在 session_part.data JSON 里。
# 上游重启后会把这些持久化状态重新显示为“运行中”（时长按旧时间戳续算），UI 停止与重启都不会改写。
# 本脚本：备份 DB → 停网关/上游 → 把 running 的 job 置为 failed，并把相关会话里残留 running 的
# 工具状态标记为 error → 校验无残留。任何一步不满足预期都会中止且不改 DB（事务回滚）。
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

echo "== 修复前：残留 running 的 job 与工具调用 =="
python3 - "$DB" <<'PY'
import sqlite3,sys,json,time
con=sqlite3.connect(f"file:{sys.argv[1]}?mode=ro",uri=True); con.row_factory=sqlite3.Row
tables={r[0] for r in con.execute("SELECT name FROM sqlite_master WHERE type='table'")}
missing=[t for t in ("job","session_part") if t not in tables]
if missing:
    print("缺少预期的表:",missing,"实际表:",sorted(tables)); print("已中止，未修改数据库"); sys.exit(1)
now=int(time.time()*1000)
def is_tool_state(st):
    return isinstance(st,dict) and st.get("status")=="running" and any(k in st for k in ("input","output","title"))
def count_running(obj):
    n=0
    if isinstance(obj,dict):
        if is_tool_state(obj.get("state")): n+=1
        for v in obj.values(): n+=count_running(v)
    elif isinstance(obj,list):
        for v in obj: n+=count_running(v)
    return n
jobs=con.execute("SELECT id,kind,title,session_id,child_session_id,time_created FROM job WHERE status='running'").fetchall()
for j in jobs:
    age=(now-(j["time_created"] or now))/3600000
    print("job",j["id"][:24],j["kind"],j["title"],"child=",(j["child_session_id"] or "")[:24],f"已运行 {age:.1f} 小时")
print(f"running job 共 {len(jobs)} 条")
total=0
for r in con.execute("SELECT data FROM session_part"):
    total+=count_running(json.loads(r[0]))
print(f"session_part 中 running 工具状态共 {total} 条")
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

python3 - "$DB" <<'PY'
import sqlite3,sys,json,time
con=sqlite3.connect(sys.argv[1]); con.row_factory=sqlite3.Row
tables={r[0] for r in con.execute("SELECT name FROM sqlite_master WHERE type='table'")}
if not {"job","session_part"} <= tables:
    print("缺少预期的表，实际表:",sorted(tables)); print("已中止，未修改数据库"); sys.exit(1)
now=int(time.time()*1000)
ERR="任务长时间未完成，为恢复会话已手动终止。"
def is_tool_state(st):
    return isinstance(st,dict) and st.get("status")=="running" and any(k in st for k in ("input","output","title"))
def patch_obj(obj):
    n=0
    if isinstance(obj,dict):
        st=obj.get("state")
        if is_tool_state(st):
            start=((st.get("time") or {}).get("start") or 0)
            age=(now-start)/3600000 if start else 0
            st["status"]="error"
            st["error"]=f"任务长时间未完成（已运行 {age:.1f} 小时），为恢复会话已手动终止。"
            st.setdefault("time",{})["end"]=now
            n+=1
        for v in obj.values(): n+=patch_obj(v)
    elif isinstance(obj,list):
        for v in obj: n+=patch_obj(v)
    return n
def count_obj(obj):
    n=0
    if isinstance(obj,dict):
        if is_tool_state(obj.get("state")): n+=1
        for v in obj.values(): n+=count_obj(v)
    elif isinstance(obj,list):
        for v in obj: n+=count_obj(v)
    return n

patched_jobs=0; scoped=None
try:
    con.execute("BEGIN IMMEDIATE")
    jobs=con.execute("SELECT rowid,id,session_id,child_session_id,time_created FROM job WHERE status='running'").fetchall()
    sessions=set()
    for j in jobs:
        age=(now-(j["time_created"] or now))/3600000
        con.execute("UPDATE job SET status='failed', error=?, time_updated=? WHERE rowid=?",
                    (f"任务长时间未完成（已运行 {age:.1f} 小时），为恢复会话已手动终止。", now, j["rowid"]))
        patched_jobs+=1
        if j["session_id"]: sessions.add(j["session_id"])
        if j["child_session_id"]: sessions.add(j["child_session_id"])
    if sessions: scoped=sessions
    print(f"job: 已修复 {patched_jobs} 条" + (f"，范围会话 {len(sessions)} 个" if scoped else "（无 running job，处理全部会话）"))

    patched_parts=0
    for r in con.execute("SELECT rowid,session_id,data FROM session_part").fetchall():
        if scoped is not None and r["session_id"] not in scoped: continue
        d=json.loads(r["data"]); n=patch_obj(d)
        if n:
            con.execute("UPDATE session_part SET data=?, time_updated=? WHERE rowid=?",(json.dumps(d,ensure_ascii=False),now,r["rowid"]))
            patched_parts+=n
    patched_msgs=0
    if "session_message" in tables:
        for r in con.execute("SELECT rowid,session_id,data FROM session_message").fetchall():
            if scoped is not None and r["session_id"] not in scoped: continue
            d=json.loads(r["data"]); n=patch_obj(d)
            if n:
                con.execute("UPDATE session_message SET data=?, time_updated=? WHERE rowid=?",(json.dumps(d,ensure_ascii=False),now,r["rowid"]))
                patched_msgs+=n
    con.commit()
except Exception as e:
    con.rollback(); print("修复失败已回滚:",e); sys.exit(1)
con.execute("PRAGMA wal_checkpoint(TRUNCATE)")

left_jobs=con.execute("SELECT count(*) FROM job WHERE status='running'").fetchone()[0]
left_parts=0; left_msgs=0
for r in con.execute("SELECT session_id,data FROM session_part"):
    if scoped is not None and r[0] not in scoped: continue
    left_parts+=count_obj(json.loads(r[1]))
if "session_message" in tables:
    for r in con.execute("SELECT session_id,data FROM session_message"):
        if scoped is not None and r[0] not in scoped: continue
        left_msgs+=count_obj(json.loads(r[1]))
print(f"已修复 job {patched_jobs} 条 / session_part {patched_parts} 处 / session_message {patched_msgs} 处；范围内仍 running: job={left_jobs} part={left_parts} message={left_msgs}")
PY
[ $? -eq 0 ] || { echo "修复失败（数据库已回滚），备份在: $BK"; exit 1; }
echo "全部完成。备份在: $BK"
echo "请到应用中心启动 Fncode for OpenCode，再打开该会话确认。"
