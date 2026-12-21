#!/bin/bash
# FPK 产物门禁：存在性/成员/体积/签名（可选或强制）/上游架构、二进制与元数据
# 用法: verify-fpk.sh <file.fpk> [--require-signature]
# 注意: fnpack 失败时退出码仍可能为 0，因此必须以产物与内容断言为准。
set -euo pipefail
FPK="${1:?usage: $0 <file.fpk> [--require-signature]}"
MODE="${2:-}"
case "$MODE" in ""|--require-signature) ;; *) echo "usage: $0 <file.fpk> [--require-signature]" >&2; exit 2 ;; esac
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BASELINE="$ROOT/docs/upstream-baseline.json"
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
tar -xzf "$FPK" -C "$TMP" app.tgz manifest
APP_LIST="$(tar -tzf "$TMP/app.tgz")"
for m in server/opencode server/gateway-proxy.mjs server/UPSTREAM-INFO.json server/BASELINE NOTICE licenses/Apache-2.0.txt licenses/OpenCode-MIT.txt; do
  grep -qx "$m" <<<"$APP_LIST" || { echo "FAIL: missing app member $m"; exit 1; }
done
if grep -qE '^server/ui(/|$)' <<<"$APP_LIST"; then
  echo "FAIL: package bundles static UI under server/ui (2.6.1+ serves UI from the upstream binary)"; exit 1
fi
tar -xzf "$TMP/app.tgz" -C "$TMP" server/UPSTREAM-INFO.json server/opencode server/gateway-proxy.mjs server/BASELINE
python3 - "$TMP/server/UPSTREAM-INFO.json" "$BASELINE" "$TMP/server/opencode" "$TMP/manifest" "$TMP/server/BASELINE" <<'PY'
import json,sys,hashlib,os
info=json.load(open(sys.argv[1])); base=json.load(open(sys.argv[2]))
binp=sys.argv[3]; manifest=open(sys.argv[4],encoding='utf-8').read(); pkg_baseline=open(sys.argv[5],encoding='utf-8').read().strip()
def field(name):
    vals=[l.split('=',1)[1].strip() for l in manifest.splitlines() if l.strip().startswith(name) and l.split('=',1)[0].strip()==name]
    assert vals, f"manifest missing {name}"
    return vals[0]
platform=field('platform'); ver=field('version')
assert ver.split("-",1)[0]==str(base.get("upstream")), f"manifest version {ver} must be based on upstream baseline {base.get('upstream')}"
assert field("maintainer_url")=="https://github.com/anomalyco/opencode", "manifest maintainer_url must point to upstream OpenCode repo"
assert field("distributor_url")=="https://github.com/lujih/fnos-opencode", "manifest distributor_url must point to publisher repo"
assert platform in ('x86','arm'), f"unsupported manifest platform {platform}"
assert platform in base.get('architectures',{}), f"baseline has no architecture {platform}"
a=base['architectures'][platform]
assert info.get("upstream")==base.get("upstream"), f"UPSTREAM-INFO upstream {info.get('upstream')} != baseline {base.get('upstream')}"
assert info.get("arch")==platform, f"UPSTREAM-INFO arch {info.get('arch')} != manifest platform {platform}"
assert info.get("platform")==platform, f"UPSTREAM-INFO platform {info.get('platform')} != manifest platform {platform}"
assert info.get("binarySha256")==a["binarySha256"], "UPSTREAM-INFO binarySha256 != baseline for arch"
assert info.get("archiveSha256")==a["archiveSha256"], "UPSTREAM-INFO archiveSha256 != baseline for arch"
assert info.get("archiveSize")==a["archiveSize"], "UPSTREAM-INFO archiveSize != baseline for arch"
assert info.get("binarySize")==a["binarySize"], "UPSTREAM-INFO binarySize != baseline for arch"
assert info.get("binaryVersion")==a["binaryVersion"], "UPSTREAM-INFO binaryVersion != baseline for arch"
assert (info.get("ui") or {}).get("mode")=="upstream-bundled", "UPSTREAM-INFO ui.mode != upstream-bundled"
actual=hashlib.sha256(open(binp,'rb').read()).hexdigest()
assert actual==a["binarySha256"], "packaged opencode binary sha256 != upstream baseline for arch"
assert os.path.getsize(binp)==a["binarySize"], "packaged opencode binary size != baseline for arch"
assert pkg_baseline==str(base.get("upstream")), f"server/BASELINE {pkg_baseline} != baseline {base.get('upstream')}"
assert info.get("fpkVersion")==ver, f"UPSTREAM-INFO fpkVersion {info.get('fpkVersion')} != manifest {ver}"
print(f"[verify] upstream metadata ok: {info.get('upstream')} {platform} binary={info.get('binarySha256')[:12]}")
PY
python3 - "$TMP/server/gateway-proxy.mjs" <<'PY'
import sys
s=open(sys.argv[1],encoding='utf-8').read()
for feature in ("ui-settings-bootstrap","injectSettingsSync","upstream-bundled","x-fnos-adapter","session_asset"):
    assert feature in s, f"gateway missing expected feature: {feature}"
assert "OPENCODE_UI_DIR" not in s, "gateway still expects static UI directory"
assert "nativeFetch" not in s, "gateway still carries the removed credential shim"
print("[verify] gateway proxy ok (upstream UI proxy + settings sync/CSRF adapter)")
PY
echo "[verify] app members ok"
if echo "$LIST" | grep -q '^META-INF/signature.json$'; then
  for m in META-INF/signature.json META-INF/checksums.json META-INF/developer.crt; do
    grep -qx "$m" <<<"$LIST" || { echo "FAIL: signed package missing $m"; exit 1; }
  done
  echo "[verify] signed package"
else
  [ "$MODE" != "--require-signature" ] || { echo "FAIL: signature required but package is unsigned"; exit 1; }
  echo "[verify] unsigned package (local/CI only)"
fi
echo "$LIST" | grep -q '^LICENSE$' || echo "WARN: LICENSE missing at top level"
echo "[verify] ok"
