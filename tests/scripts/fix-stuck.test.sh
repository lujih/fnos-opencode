#!/bin/bash
# fix-stuck-subagents.sh 回归：模拟 opencode.db，验证备份、残留修复与表结构不符时中止。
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
con.execute("CREATE TABLE part(id TEXT PRIMARY KEY, session_id TEXT, message_id TEXT, time_created INTEGER, time_updated INTEGER, data TEXT)")
now=int(time.time()*1000)
def ins(i,d): con.execute("INSERT INTO part VALUES (?,?,?,?,?,?)",(i,'ses_child1','msg_1',now,now,json.dumps(d,ensure_ascii=False)))
ins('prt_1',{"type":"tool","tool":"task","callID":"c1","state":{"status":"running","input":{"description":"提取第81章事实"},"time":{"start":now-49*3600*1000}}})
ins('prt_2',{"type":"tool","tool":"bash","callID":"c2","state":{"status":"completed","input":{},"time":{"start":now-1000,"end":now}}})
ins('prt_3',{"type":"text","text":"hello"})
con.commit(); con.close()
PY
}

make_db
FNOS_DATA_DIR="$T/data" FNOS_BACKUP_ROOT="$T/root" FNOS_SKIP_STOP=1 bash "$ROOT/scripts/fix-stuck-subagents.sh" > "$T/run1.log" 2>&1
grep -q "已修复 1 条，仍 running: 0" "$T/run1.log" || { cat "$T/run1.log"; echo "FAIL: 第一次运行结果不符"; exit 1; }
ls "$T"/root/opencode-stuckfix-*/opencode.db.bak >/dev/null || { echo "FAIL: 未生成备份"; exit 1; }
python3 - "$DB" <<'PY'
import sqlite3,json,sys
con=sqlite3.connect(sys.argv[1]); con.row_factory=sqlite3.Row
rows={r["id"]:json.loads(r["data"]) for r in con.execute("SELECT id,data FROM part")}
assert rows["prt_1"]["state"]["status"]=="error", rows["prt_1"]
assert "手动终止" in rows["prt_1"]["state"]["error"], rows["prt_1"]
assert rows["prt_2"]["state"]["status"]=="completed", rows["prt_2"]
assert rows["prt_3"]["text"]=="hello", rows["prt_3"]
print("ok   running->error，completed/text 未动")
PY

# 幂等：第二次运行应修复 0 条
FNOS_DATA_DIR="$T/data" FNOS_BACKUP_ROOT="$T/root" FNOS_SKIP_STOP=1 bash "$ROOT/scripts/fix-stuck-subagents.sh" > "$T/run2.log" 2>&1
grep -q "已修复 0 条，仍 running: 0" "$T/run2.log" || { cat "$T/run2.log"; echo "FAIL: 第二次运行结果不符"; exit 1; }
echo "ok   幂等（第二次修复 0 条）"

# 表结构不符：必须非零退出且不改数据
rm -f "$DB"
python3 - "$DB" <<'PY'
import sqlite3,sys
con=sqlite3.connect(sys.argv[1])
con.execute("CREATE TABLE part(id TEXT PRIMARY KEY, data TEXT)")
con.execute("INSERT INTO part VALUES ('x','{}')"); con.commit(); con.close()
PY
if FNOS_DATA_DIR="$T/data" FNOS_BACKUP_ROOT="$T/root" FNOS_SKIP_STOP=1 bash "$ROOT/scripts/fix-stuck-subagents.sh" > "$T/run3.log" 2>&1; then
  echo "FAIL: 表结构不符时仍返回 0"; exit 1
fi
python3 - "$DB" <<'PY'
import sqlite3,sys
con=sqlite3.connect(sys.argv[1])
assert con.execute("SELECT data FROM part WHERE id='x'").fetchone()[0]=='{}'
print("ok   表结构不符时中止且未改数据")
PY

echo "== all passed =="
