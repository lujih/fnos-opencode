HERE="$(cd "$(dirname "$0")" && pwd)"
KEY="${1:-/root/developer.key}"
CRT="$HERE/developer.crt"
REPO="$(cd "$HERE/.." && pwd)"
SRC_APP="$REPO/apps/opencode-fnos"
APP="$HERE/apps/opencode-fnos"
fail(){ echo "FAIL: $*" >&2; exit 1; }

# --- 0) 用仓库源码刷新签名输入（避免 sign-build 陈旧）---
[ -d "$SRC_APP" ] || fail "源应用目录不存在：$SRC_APP"
mkdir -p "$APP/app/server"
# 干净 clone 中 sign-build/apps 不存在：先用构建产物（build-fpk.sh 会生成 repo app/server）初始化签名输入
if [ -f "$SRC_APP/app/server/opencode" ]; then
  cp -f "$SRC_APP/app/server/opencode" "$APP/app/server/opencode"
  chmod +x "$APP/app/server/opencode"
fi
# OpenCode 2.6.1 起 UI 内置于二进制；移除旧版可能残留的静态 UI
rm -rf "$APP/app/server/ui" "$APP/app/server/BUILD-INFO.json"
[ -f "$APP/app/server/opencode" ] || fail "签名输入缺少 server/opencode（先运行 ./scripts/build-fpk.sh 或准备二进制）"
for p in manifest cmd config wizard i18n ICON.PNG ICON_256.PNG LICENSE; do
  [ -e "$SRC_APP/$p" ] || fail "源应用缺少 $p"
  rm -rf "$APP/$p"; cp -a "$SRC_APP/$p" "$APP/$p"
done
rm -rf "$APP/app/ui"; cp -a "$SRC_APP/app/ui" "$APP/app/ui"
[ -f "$SRC_APP/app/NOTICE" ] && cp -a "$SRC_APP/app/NOTICE" "$APP/app/NOTICE"
cp -f "$REPO/packages/opencode-gateway/gateway-proxy.mjs" "$APP/app/server/gateway-proxy.mjs" || fail "网关源文件缺失"
[ -f "$SRC_APP/app/server/BASELINE" ] && cp -f "$SRC_APP/app/server/BASELINE" "$APP/app/server/BASELINE"
# 校验网关适配层与当前源码一致且包含关键能力（2.6.1：上游 UI 反代 + 设置同步脚本注入）
cmp -s "$REPO/packages/opencode-gateway/gateway-proxy.mjs" "$APP/app/server/gateway-proxy.mjs" || fail "网关适配层复制失败/不一致"
for feature in 'upstream.pid' 'x-forwarded-host' 'PROJECT-PATHS' 'cleanupLegacyLinks' 'update: "disable"' 'ui-settings-bootstrap' 'ui-settings' 'injectSettingsSync' 'upstream-bundled' 'FNOS_UI_CREDENTIAL_SHIM' 'x-fnos-adapter' 'session_asset'; do
  grep -q "$feature" "$APP/app/server/gateway-proxy.mjs" || fail "网关适配层缺少必要能力：$feature"
done
# 已回归上游原生：不应再出现自定义权限/模型配置注入
grep -q 'GATEWAY_API_KEY\|providerConfig\|RESTRICTED_MODE' "$APP/app/server/gateway-proxy.mjs" && fail "网关仍包含已移除的自定义模式/模型注入" || true
bash "$REPO/scripts/dev-check.sh" >/dev/null || fail "dev-check 失败（i18n 占位符/语法/JSON/文档链接）"
echo "[sign] 已刷新签名输入（manifest $(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$APP/manifest")）"

# 上游一致性：二进制 SHA256 必须与 docs/upstream-baseline.json 一致，并写入包内审计元数据
python3 - "$APP/app/server/opencode" "$REPO/docs/upstream-baseline.json" "$APP/app/server/UPSTREAM-INFO.json" <<'PY'
import json,sys,hashlib,os,time
binp, base, out = sys.argv[1], sys.argv[2], sys.argv[3]
d=json.load(open(base))
sha=hashlib.sha256(open(binp,'rb').read()).hexdigest()
if sha!=d["binarySha256"]:
    raise SystemExit(f"FAIL: opencode binary sha256 {sha} != baseline {d['binarySha256']} (upstream integrity)")
d["binarySha256"]=sha
manifest=os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(binp))),"manifest")
d["fpkVersion"]=open(manifest).read().split("version")[1].split("=")[1].split()[0]
d["builtAt"]=time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
json.dump(d,open(out,"w"),ensure_ascii=False,indent=2)
print("[sign] upstream-integrity OK:",sha)
PY

[ -r "$KEY" ] || fail "私钥不可读：$KEY（请在 Root 终端运行，或传入正确路径）"
[ -r "$CRT" ] || fail "证书缺失：$CRT"

echo "== 校验私钥与证书是否配对 =="
CERT_PUB="$(openssl x509 -in "$CRT" -noout -pubkey 2>/dev/null)"
KEY_PUB="$(openssl pkey -in "$KEY" -pubout 2>/dev/null)"
[ "$CERT_PUB" = "$KEY_PUB" ] || fail "私钥与证书不匹配（请确认 developer.crt 是用这套 key 的 CSR 签发的）"
echo "OK: key/crt 匹配"

echo "== 导入 fnpack 证书 =="
fnpack cert import -key "$KEY" -crt "$CRT"
fnpack cert status || true

echo "== 签名构建 =="
cd "$HERE"
rm -f opencode-fnos.fpk
fnpack build -d "$HERE/apps/opencode-fnos"
[ -f opencode-fnos.fpk ] || fail "fnpack 未生成产物（检查输出中的 Packing failed）"
VER="$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$HERE/apps/opencode-fnos/manifest")"
UPVER="$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["upstream"])' "$REPO/docs/upstream-baseline.json" 2>/dev/null || echo 2.6.1)"
OUT="opencode-fnos-x86-v${VER}-oc-${UPVER}-signed.fpk"
mv -f opencode-fnos.fpk "$OUT"
chmod 644 "$OUT"
echo "== 产物 =="
ls -la "$OUT"
sha256sum "$OUT"
tar -tzf "$OUT" | grep -E '^META-INF/' || echo "WARN: 包内未见 META-INF（可能未签名）"
bash "$REPO/scripts/verify-fpk.sh" "$HERE/$OUT"
echo "SIGNED_PACKAGE=$HERE/$OUT"
