#!/bin/bash
# fix-stuck-subagents.sh 回归（2.6.7 实际布局）：job + session_part + session_message。
# 验证：running job 置 failed、相关会话残留修复、无关会话不动、无 job 时回退全量、缺表中止。
# 用法: bash tests/scripts/fix-stuck.test.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/data/opencode" "$T/root"
DB="$T/data/opencode/opencode.db"

make_db() {
  python3 - "$DB" <<'PY'
import sqlite3,json,sys,time
con=sqlite3.connect(sys.argv[1])
con.executescript("""
CREATE TABLE job(notification_id TEXT, id TEXT, session_id TEXT, child_session_id TEXT, kind TEXT, title TEXT, status TEXT, output TEXT, error TEXT, recovery TEXT, time_created INTEGER, time_updated INTEGER);
CREATE TABLE session_part(message_id TEXT, session_id TEXT, ordinal INTEGER, type TEXT, call_id TEXT, time_created INTEGER, time_updated INTEGER, data TEXT);
CREATE TABLE session_message(id TEXT, session_id TEXT, type TEXT, seq INTEGER, time_created INTEGER, time_updated INTEGER, data TEXT);
""")
now=int(time.time()*1000)
con.execute("INSERT INTO job VALUES (?,?,?,?,?,?,?,?,?,?,?,?)",
  ('n1','job_1','ses_parent','ses_child1','subagent','提取第81章事实','running','','','', now-49*3600*1000, now-49*3600*1000))
def part(mid,sid,ordinal,data):
    con.execute("INSERT INTO session_part VALUES (?,?,?,?,?,?,?,?)",(mid,sid,ordinal,data.get("type","tool"),data.get("callID",""),now,now,json.dumps(data,ensure_ascii=False)))
def tool(status,start):
    return {"type":"tool","tool":"task","callID":"c1","state":{"status":status,"input":{"description":"x"},"time":{"start":start}}}
part('m1','ses_parent',0,tool("running",now-49*3600*1000))   # 相关会话：应修复
part('m2','ses_child1',0,tool("running",now-49*3600*1000))  # 子会话：应修复
part('m3','ses_other',0,tool("running",now-49*3600*1000))   # 无关会话：有 job 时不动
part('m4','ses_parent',1,tool("completed",now-1000))        # 已完成：不动
part('m5','ses_parent',2,{"type":"text","text":"running is a word"})  # 文本含 running：不动
con.execute("INSERT INTO session_message VALUES (?,?,?,?,?,?,?)",
  ('msg1','ses_parent','assistant',1,now,now,json.dumps({"state":{"status":"running","input":{}}})))
con.commit(); con.close()
PY
}

make_db
FNOS_DATA_DIR="$T/data" FNOS_BACKUP_ROOT="$T/root" FNOS_SKIP_STOP=1 bash "$ROOT/scripts/fix-stuck-subagents.sh" > "$T/run1.log" 2>&1
grep -q "已修复 job 1 条 / session_part 2 处 / session_message 1 处" "$T/run1.log" || { cat "$T/run1.log"; echo "FAIL: 第一次运行结果不符"; exit 1; }
ls "$T"/root/opencode-stuckfix-*/opencode.db.bak >/dev/null || { echo "FAIL: 未生成备份"; exit 1; }
python3 - "$DB" <<'PY'
import sqlite3,json,sys
con=sqlite3.connect(sys.argv[1]); con.row_factory=sqlite3.Row
job=con.execute("SELECT status,error FROM job WHERE id='job_1'").fetchone()
assert job["status"]=="failed" and "手动终止" in job["error"], dict(job)
parts={(r["message_id"]):json.loads(r["data"]) for r in con.execute("SELECT message_id,data FROM session_part")}
assert parts["m1"]["state"]["status"]=="error", parts["m1"]
assert parts["m2"]["state"]["status"]=="error", parts["m2"]
assert parts["m3"]["state"]["status"]=="running", parts["m3"]   # 有 job 时无关会话不动
assert parts["m4"]["state"]["status"]=="completed", parts["m4"]
assert parts["m5"]["text"]=="running is a word", parts["m5"]
msg=json.loads(con.execute("SELECT data FROM session_message WHERE id='msg1'").fetchone()[0])
assert msg["state"]["status"]=="error", msg
print("ok   job failed、相关会话修复、无关会话与文本未动")
PY

# 无 running job 时回退全量：第二次运行应修复 ses_other 的残留
FNOS_DATA_DIR="$T/data" FNOS_BACKUP_ROOT="$T/root" FNOS_SKIP_STOP=1 bash "$ROOT/scripts/fix-stuck-subagents.sh" > "$T/run2.log" 2>&1
grep -q "已修复 job 0 条 / session_part 1 处" "$T/run2.log" || { cat "$T/run2.log"; echo "FAIL: 第二次运行结果不符"; exit 1; }
echo "ok   无 job 时回退全量清理"

# 缺表：必须非零退出且不改数据
rm -f "$DB"
python3 - "$DB" <<'PY'
import sqlite3,sys
con=sqlite3.connect(sys.argv[1])
con.execute("CREATE TABLE something(id TEXT, data TEXT)")
con.execute("INSERT INTO something VALUES ('x','{}')"); con.commit(); con.close()
PY
if FNOS_DATA_DIR="$T/data" FNOS_BACKUP_ROOT="$T/root" FNOS_SKIP_STOP=1 bash "$ROOT/scripts/fix-stuck-subagents.sh" > "$T/run3.log" 2>&1; then
  echo "FAIL: 缺表时仍返回 0"; exit 1
fi
python3 - "$DB" <<'PY'
import sqlite3,sys
con=sqlite3.connect(sys.argv[1])
assert con.execute("SELECT data FROM something WHERE id='x'").fetchone()[0]=='{}'
print("ok   缺表时中止且未改数据")
PY

echo "== all passed =="
