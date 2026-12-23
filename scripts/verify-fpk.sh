#!/bin/bash
# FPK 产物门禁：存在性/成员/体积/签名（可选或强制）/上游架构、二进制与元数据
# 用法: verify-fpk.sh <file.fpk> [--require-signature]
# 注意: fnpack 失败时退出码仍可能为 0，因此必须以产物与内容断言为准。
set -euo pipefail
FPK="${1:?usage: $0 <file.fpk> [--require-signature] [--no-source-compare]}"
shift
MODE=""
SOURCE_COMPARE=1
for arg in "$@"; do
  case "$arg" in
    --require-signature) MODE="--require-signature" ;;
    --no-source-compare) SOURCE_COMPARE=0 ;;
    *) echo "usage: $0 <file.fpk> [--require-signature] [--no-source-compare]" >&2; exit 2 ;;
  esac
done
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BASELINE="$ROOT/docs/upstream-baseline.json"
[ -f "$FPK" ] || { echo "FAIL: missing $FPK"; exit 1; }
SIZE=$(stat -c%s "$FPK")
echo "[verify] $FPK size=$SIZE"
[ "$SIZE" -le 209715200 ] || { echo "FAIL: FPK > 200 MiB (measured $((SIZE/1048576)) MiB)"; exit 1; }
[ "$SIZE" -le 157286400 ] || echo "[verify] WARN: FPK $((SIZE/1048576)) MiB exceeds 150 MiB baseline; confirm platform upload limit (A3b)"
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
mkdir -p "$TMP/app"
tar -xzf "$TMP/app.tgz" -C "$TMP/app"
python3 - "$TMP/app/server/UPSTREAM-INFO.json" "$BASELINE" "$TMP/app/server/opencode" "$TMP/manifest" "$TMP/app/server/BASELINE" <<'PY'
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
python3 - "$TMP/app/server/gateway-proxy.mjs" <<'PY'
import sys
s=open(sys.argv[1],encoding='utf-8').read()
for feature in ("ui-settings-bootstrap","injectSettingsSync","upstream-bundled","x-fnos-adapter","session_asset"):
    assert feature in s, f"gateway missing expected feature: {feature}"
assert "OPENCODE_UI_DIR" not in s, "gateway still expects static UI directory"
assert "nativeFetch" not in s, "gateway still carries the removed credential shim"
print("[verify] gateway proxy ok (upstream UI proxy + settings sync/CSRF adapter)")
PY

# --- R-11：包内适配层文件必须与仓库源码一致 ---
if [ "$SOURCE_COMPARE" = 1 ]; then
python3 - "$TMP/app" "$ROOT" <<'PY'
import hashlib, os, sys

pkg, root = sys.argv[1], sys.argv[2]
app_root = os.path.join(root, "apps/opencode-fnos")
app_src = os.path.join(app_root, "app")
gw_src = os.path.join(root, "packages/opencode-gateway/gateway-proxy.mjs")
skip = {"server/opencode", "server/opencode-arm", "server/UPSTREAM-INFO.json"}

def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()

def repo_path(rel):
    # fnpack 把 config/ 放在 app.tgz 根，其余应用文件来自 app/
    return os.path.join(app_root, rel) if rel.startswith("config/") else os.path.join(app_src, rel)

bad, checked, seen = [], 0, set()
for dirpath, _, files in os.walk(pkg):
    for fn in files:
        p = os.path.join(dirpath, fn)
        rel = os.path.relpath(p, pkg)
        if rel in skip:
            continue
        seen.add(rel)
        src = gw_src if rel == "server/gateway-proxy.mjs" else repo_path(rel)
        if not os.path.isfile(src):
            bad.append(f"{rel}: missing in repo source")
        elif sha256(p) != sha256(src):
            bad.append(f"{rel}: package != repo source")
        else:
            checked += 1
for base, prefix in ((app_src, ""), (os.path.join(app_root, "config"), "config/")):
    for dirpath, _, files in os.walk(base):
        for fn in files:
            rel = prefix + os.path.relpath(os.path.join(dirpath, fn), base)
            if rel in seen or rel in skip:
                continue
            bad.append(f"{rel}: tracked in repo but missing from package")
if bad:
    print("FAIL: package/source mismatch:")
    for b in bad:
        print("  " + b)
    sys.exit(1)
print(f"[verify] package files match repo source ({checked} files)")
PY
else
  echo "[verify] app source comparison skipped (--no-source-compare)"
fi

echo "[verify] app members ok"

# --- 包完整性：逐成员 SHA256（checksums.json）+ manifest md5(app.tgz) ---
SOURCE_COMPARE="$SOURCE_COMPARE" python3 - "$FPK" "$ROOT" <<'PY'
import hashlib, json, os, re, sys, tarfile

fpk = sys.argv[1]
root = sys.argv[2]

def norm(name):
    while name.startswith("./"):
        name = name[2:]
    return name

with tarfile.open(fpk, "r:gz") as tf:
    digests = {}
    payload = {}
    app_md5 = hashlib.md5()
    for m in tf:
        name = norm(m.name)
        if m.isdir():
            continue
        if not m.isfile():
            sys.exit(f"FAIL: package member {name!r} is a link or special file")
        f = tf.extractfile(m)
        h = hashlib.sha256()
        keep = name in ("manifest", "META-INF/checksums.json")
        buf = bytearray()
        while True:
            chunk = f.read(1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
            if name == "app.tgz":
                app_md5.update(chunk)
            if keep:
                buf += chunk
        digests[name] = h.hexdigest()
        if keep:
            payload[name] = bytes(buf)

manifest = payload["manifest"].decode("utf-8")

def field(name):
    vals = [l.split("=", 1)[1].strip() for l in manifest.splitlines()
            if l.strip().startswith(name) and l.split("=", 1)[0].strip() == name]
    if not vals:
        sys.exit(f"FAIL: manifest missing {name}")
    return vals[0]

want_md5 = field("checksum")
got_md5 = app_md5.hexdigest()
if got_md5 != want_md5:
    sys.exit(f"FAIL: manifest checksum {want_md5} != md5(app.tgz) {got_md5}")
print(f"[verify] manifest checksum == md5(app.tgz) ({got_md5})")

# 顶层适配层文件必须与仓库源码一致（manifest 仅允许 platform 行被 staging 重写）
def compare_source():
    app_src = os.path.join(root, "apps/opencode-fnos")

    def src_sha256(p):
        h = hashlib.sha256()
        with open(p, "rb") as f:
            for chunk in iter(lambda: f.read(1024 * 1024), b""):
                h.update(chunk)
        return h.hexdigest()

    bad, checked = [], 0
    for path in sorted(digests):
        if path in ("app.tgz", "manifest") or path.startswith("META-INF/"):
            continue
        src = os.path.join(app_src, path)
        if not os.path.isfile(src):
            bad.append(f"{path}: missing in repo source")
        elif src_sha256(src) != digests[path]:
            bad.append(f"{path}: package != repo source")
        else:
            checked += 1
    platform = field("platform")
    src_manifest = open(os.path.join(app_src, "manifest"), encoding="utf-8").read()
    expected_manifest = re.sub(r"(?m)^platform\s*=.*$", f"platform                   = {platform}", src_manifest)

    def strip_checksum(text):
        # fnpack 构建时会把 md5(app.tgz) 作为 checksum 行追加到 manifest；该值已单独校验
        return "\n".join(l for l in text.splitlines() if l.split("=", 1)[0].strip() != "checksum")

    if strip_checksum(expected_manifest) != strip_checksum(manifest):
        bad.append("manifest: package != repo source (platform/checksum lines excluded)")
    else:
        checked += 1
    if bad:
        sys.exit("FAIL: package/source mismatch: " + "; ".join(bad))
    print(f"[verify] top-level files match repo source ({checked} files)")

if os.environ.get("SOURCE_COMPARE", "1") == "1":
    compare_source()
else:
    print("[verify] source comparison skipped (--no-source-compare)")

if "META-INF/checksums.json" not in payload:
    print("[verify] checksums.json absent (unsigned package); only manifest checksum checked")
    sys.exit(0)

cs = json.loads(payload["META-INF/checksums.json"])
if cs.get("version") != 1:
    sys.exit(f"FAIL: unsupported checksums.json version {cs.get('version')!r}")
if cs.get("hash") != "sha256":
    sys.exit(f"FAIL: unsupported checksums.json hash {cs.get('hash')!r}")
entries = cs.get("files")
if not entries:
    sys.exit("FAIL: checksums.json has no files")
seen = set()
for e in entries:
    path = e.get("path", "")
    want = e.get("sha256", "")
    if path in seen:
        sys.exit(f"FAIL: duplicate checksums entry {path!r}")
    seen.add(path)
    if not path or path.startswith("/") or ".." in path.split("/"):
        sys.exit(f"FAIL: unsafe checksums path {path!r}")
    if path not in digests:
        sys.exit(f"FAIL: checksums member missing from package: {path}")
    if digests[path] != want:
        sys.exit(f"FAIL: checksums mismatch for {path}: expected {want}, got {digests[path]}")
extra = sorted(set(digests) - seen - {"META-INF/checksums.json", "META-INF/signature.json", "META-INF/developer.crt"})
if extra:
    sys.exit(f"FAIL: package members not covered by checksums.json: {extra}")
print(f"[verify] checksums ok: {len(entries)}/{len(entries)} files match META-INF/checksums.json")
PY

if grep -qx 'META-INF/signature.json' <<<"$LIST"; then
  for m in META-INF/signature.json META-INF/checksums.json META-INF/developer.crt; do
    grep -qx "$m" <<<"$LIST" || { echo "FAIL: signed package missing $m"; exit 1; }
  done
  CERT_SHA256="$(tar -xOf "$FPK" META-INF/developer.crt | openssl x509 -outform DER 2>/dev/null | sha256sum | cut -d' ' -f1)" || CERT_SHA256=""
  SIG_META="$(tar -xOf "$FPK" META-INF/signature.json)"
  read -r SIG_ALG SIG_CERT <<<"$(python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("algorithm","-"), d.get("certificate_sha256","-"))' <<<"$SIG_META")"
  [ "$SIG_ALG" = "RSA-SHA256" ] || { echo "FAIL: unexpected signature algorithm: $SIG_ALG"; exit 1; }
  [ -n "$CERT_SHA256" ] && [ "$CERT_SHA256" = "$SIG_CERT" ] || { echo "FAIL: signature certificate_sha256 ($SIG_CERT) != sha256(developer.crt DER) ($CERT_SHA256)"; exit 1; }
  echo "[verify] signature metadata ok: RSA-SHA256, certificate matches developer.crt"
  echo "[verify] NOTE: RSA 签名本身无法在本地验证（fnpack 1.3.3 无验签命令）；由 fnOS 应用中心解析验证"
  echo "[verify] signed package"
else
  [ "$MODE" != "--require-signature" ] || { echo "FAIL: signature required but package is unsigned"; exit 1; }
  echo "[verify] unsigned package (local/CI only)"
fi
grep -qx 'LICENSE' <<<"$LIST" || echo "WARN: LICENSE missing at top level"
echo "[verify] ok"
