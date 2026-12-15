#!/bin/bash
# FPK 产物门禁：存在性/成员/大小/可执行位/签名（可选）
# 注意: fnpack 失败时退出码仍可能为 0，因此必须以产物与内容断言为准。
set -euo pipefail
FPK="${1:?usage: $0 <file.fpk>}"
[ -f "$FPK" ] || { echo "FAIL: missing $FPK"; exit 1; }
SIZE=$(stat -c%s "$FPK")
echo "[verify] $FPK size=$SIZE"
[ "$SIZE" -le 209715200 ] || { echo "FAIL: FPK > 200 MiB (measured $(($SIZE/1048576)) MiB)"; exit 1; }
[ "$SIZE" -le 157286400 ] || echo "[verify] WARN: FPK $(($SIZE/1048576)) MiB exceeds 150 MiB baseline; confirm platform upload limit (A3b)"
LIST="$(tar -tzf "$FPK")"
for m in manifest app.tgz cmd/main cmd/install_callback cmd/config_callback config/privilege config/resource ICON.PNG ICON_256.PNG wizard/install; do
  grep -qx "$m" <<<"$LIST" || { echo "FAIL: missing member $m"; exit 1; }
done
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
tar -xzf "$FPK" -C "$TMP" app.tgz
APP_LIST="$(tar -tzf "$TMP/app.tgz")"
for m in server/opencode server/gateway-proxy.mjs server/ui/index.html server/UPSTREAM-INFO.json; do
  grep -qx "$m" <<<"$APP_LIST" || { echo "FAIL: missing app member $m"; exit 1; }
done
tar -xzf "$TMP/app.tgz" -C "$TMP" server/UPSTREAM-INFO.json server/ui/BUILD-INFO.json server/ui/index.html
python3 - "$TMP/server/UPSTREAM-INFO.json" "$TMP" <<'PY'
import json,sys,os,hashlib
info=json.load(open(sys.argv[1]))
ui=json.load(open(os.path.join(sys.argv[2],"server/ui/BUILD-INFO.json")))
assert info.get("upstream")==ui.get("upstream"), "UPSTREAM-INFO upstream != UI BUILD-INFO upstream"
cmd=info.get("uiBuild",{}).get("command","")
assert "/app/opencode-fnos/" in cmd, "UI base path missing in UPSTREAM-INFO"
raw=open(os.path.join(sys.argv[2],"server/ui/index.html"),'rb').read()
assert b"ui-settings-bootstrap" not in raw, "settings-sync injection leaked into upstream index.html on disk"
if ui.get("uiIndexSha256"):
    assert hashlib.sha256(raw).hexdigest()==ui["uiIndexSha256"], "UI index hash mismatch (upstream UI modified?)"
print("[verify] upstream metadata ok:",info.get("upstream"))
PY
echo "[verify] app members ok"
echo "$LIST" | grep -q '^META-INF/signature.json$' && echo "[verify] signed package" || echo "[verify] unsigned package (local/CI only)"
echo "$LIST" | grep -q '^LICENSE$' || echo "WARN: LICENSE missing at top level"
echo "[verify] ok"
