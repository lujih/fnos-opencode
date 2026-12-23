#!/bin/bash
# 为指定架构组装可打包/可签名的临时应用目录（不改动仓库源目录）。
# 用法: ./scripts/stage-app.sh <x86|arm> <dest-dir>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH="${1:?usage: $0 <x86|arm> <dest-dir>}"
DEST="${2:?usage: $0 <x86|arm> <dest-dir>}"
SRC="$ROOT/apps/opencode-fnos"
BASE="$ROOT/docs/upstream-baseline.json"
fail(){ echo "FAIL: $*" >&2; exit 1; }
case "$ARCH" in
  x86) BIN="$SRC/app/server/opencode"; PLATFORM="x86" ;;
  arm) BIN="$SRC/app/server/opencode-arm"; PLATFORM="arm" ;;
  *) fail "unsupported arch '$ARCH' (x86|arm)" ;;
esac
UPSTREAM="$(tr -d '[:space:]' < "$SRC/app/server/BASELINE" 2>/dev/null || true)"
[ "$UPSTREAM" = "$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["upstream"])' "$BASE")" ] || fail "BASELINE '$UPSTREAM' != baseline upstream"
[ -x "$BIN" ] || fail "missing executable $BIN (run ./scripts/fetch-upstream.sh $UPSTREAM $ARCH)"
[ -f "$ROOT/packages/opencode-gateway/gateway-proxy.mjs" ] || fail "missing gateway source"
# 防误删：DEST 不能是 /、HOME、应用源码、仓库根或其祖先
DEST_ABS="$(realpath -m "$DEST")"
[ "$DEST_ABS" != "/" ] || fail "refusing to use / as DEST"
[ "$DEST_ABS" != "$HOME" ] || fail "refusing to use HOME as DEST: $DEST_ABS"
case "$SRC/" in "$DEST_ABS"/*) fail "refusing to use an ancestor of the app source as DEST: $DEST_ABS" ;; esac
case "$DEST_ABS" in "$SRC"|"$SRC"/*) fail "refusing to use the app source (or a path inside it) as DEST: $DEST_ABS" ;; esac
rm -rf -- "$DEST"; mkdir -p "$DEST"
cp -a "$SRC/." "$DEST/"
rm -rf "$DEST/app/server/opencode" "$DEST/app/server/opencode-arm" "$DEST/app/server/ui" "$DEST/app/server/BUILD-INFO.json" "$DEST/app/server/UPSTREAM-INFO.json"
cp -f "$BIN" "$DEST/app/server/opencode"; chmod +x "$DEST/app/server/opencode"
cp -f "$ROOT/packages/opencode-gateway/gateway-proxy.mjs" "$DEST/app/server/gateway-proxy.mjs"
python3 - "$DEST/manifest" "$PLATFORM" <<'PY'
import re,sys
p,plat=sys.argv[1],sys.argv[2]
s=open(p,encoding='utf-8').read()
s2,n=re.subn(r'(?m)^platform\s*=.*$', f'platform                   = {plat}', s)
assert n==1, 'manifest platform line not found'
open(p,'w',encoding='utf-8').write(s2)
PY
python3 - "$ROOT" "$DEST" "$ARCH" "$UPSTREAM" "$PLATFORM" "$BIN" <<'PY'
import json,sys,hashlib,os,time,re
root,dest,arch,upstream,platform,binp=sys.argv[1:7]
d=json.load(open(os.path.join(root,'docs/upstream-baseline.json')))
if d['upstream']!=upstream: raise SystemExit(f"FAIL: BASELINE {upstream} != baseline {d['upstream']}")
a=d['architectures'][arch]
sha=hashlib.sha256(open(binp,'rb').read()).hexdigest()
if sha!=a['binarySha256']: raise SystemExit(f"FAIL: binary sha256 {sha} != baseline {a['binarySha256']}")
manifest=open(os.path.join(dest,'manifest'),encoding='utf-8').read()
ver=[l.split('=')[1].strip() for l in manifest.splitlines() if l.strip().startswith('version')][0]
epoch=os.environ.get('SOURCE_DATE_EPOCH','')
built_at=time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(int(epoch))) if epoch.isdigit() else time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
info={
  "upstream": d["upstream"], "release": d["release"], "arch": arch, "platform": platform,
  "asset": a["asset"], "archiveSize": a["archiveSize"], "archiveSha256": a["archiveSha256"],
  "binarySize": os.path.getsize(binp), "binarySha256": sha, "binaryVersion": a["binaryVersion"],
  "fpkVersion": ver, "builtAt": built_at, "ui": d["ui"],
}
json.dump(info, open(os.path.join(dest,'app/server/UPSTREAM-INFO.json'),'w',encoding='utf-8'), ensure_ascii=False, indent=2)
print(f"[stage] {arch} ({platform}) version {ver}, upstream {d['upstream']}, binary {sha[:12]}…")
PY
# 归一化 mtime，使 tar 成员时间不随构建时刻变化
if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
  find "$DEST" -exec touch -h -d "@${SOURCE_DATE_EPOCH}" {} + 2>/dev/null || true
fi
bash "$ROOT/scripts/verify-upstream-integrity.sh" "$DEST/app/server/opencode" "$ARCH"
