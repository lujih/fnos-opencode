#!/bin/bash
# 只读诊断：查看 opencode.db 的实际表结构，并找出哪些表/列含 "running" 状态。
# 不写入、不备份、不停服。用法（Root 终端）: bash scripts/diag-stuck-subagents.sh
# 环境覆盖（仅测试）：FNOS_DATA_DIR
set -u
DATA_DIR="${FNOS_DATA_DIR:-/vol1/@appdata/opencode-fnos}"
DB="$(find "$DATA_DIR" -maxdepth 5 -name opencode.db -print -quit 2>/dev/null)"
echo "DB=${DB:-<not found>}"
[ -f "$DB" ] || { echo "没找到数据库"; exit 1; }
ls -la "$DB"*
python3 - "$DB" <<'PY'
import sqlite3,sys
con=sqlite3.connect(f"file:{sys.argv[1]}?mode=ro",uri=True)
tables=[r[0] for r in con.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name")]
print("=== 表结构（表名 行数: 列） ===")
for t in tables:
    cols=[f"{r[1]}:{r[2]}" for r in con.execute(f'PRAGMA table_info("{t}")')]
    try: cnt=con.execute(f'SELECT count(*) FROM "{t}"').fetchone()[0]
    except Exception as e: cnt=f"err:{e}"
    print(f"{t} ({cnt} 行): {', '.join(cols)}")
print("=== 含 running 的文本列 ===")
for t in tables:
    cols=[r[1] for r in con.execute(f'PRAGMA table_info("{t}")')]
    for c in cols:
        try:
            n=con.execute(f'SELECT count(*) FROM "{t}" WHERE CAST("{c}" AS TEXT) LIKE ?',("%running%",)).fetchone()[0]
        except Exception:
            continue
        if n: print(f"{t}.{c}: {n} 行含 running")
PY
