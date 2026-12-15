#!/bin/bash
# 组装并打包 FPK（本地/CI 内测：--nosign；上架需先导入开发者证书）
# 用法: VERSION=0.9.0 ./scripts/build-fpk.sh [--sign]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/apps/opencode-fnos"
VERSION="$(awk -F'=' '/^version/{gsub(/ /,"",$2);print $2}' "$APP/manifest")"
mkdir -p "$ROOT/dist"
cd "$ROOT"
# 上游基线（可选：UPSTREAM=2.5.1 时写入）
if [ -n "${UPSTREAM:-}" ]; then
  printf '%s\n' "$UPSTREAM" > "$APP/app/server/BASELINE"
fi
UPSTREAM_VER="$(cat "$APP/app/server/BASELINE" 2>/dev/null || echo 2.5.1)"

# 构建产物按需从 sign-build 引导（仓库不再保留 438MB 重复二进制/UI；sign-build/apps 为签名输入缓存）
ART="$ROOT/sign-build/apps/opencode-fnos/app/server"
if [ ! -f "$APP/app/server/opencode" ] || [ ! -d "$APP/app/server/ui" ]; then
  if [ -f "$ART/opencode" ] && [ -d "$ART/ui" ]; then
    mkdir -p "$APP/app/server"
    [ -f "$APP/app/server/opencode" ] || { cp -f "$ART/opencode" "$APP/app/server/opencode"; chmod +x "$APP/app/server/opencode"; }
    [ -d "$APP/app/server/ui" ] || cp -a "$ART/ui" "$APP/app/server/ui"
    echo "[build] artifacts bootstrapped from sign-build/apps"
  else
    echo "[build] missing app/server/opencode or ui (run scripts/fetch-upstream.sh + scripts/build-ui.sh, or keep sign-build/apps available)"; exit 1
  fi
fi
# 生成 UI/BUILD-INFO.json（含上游 UI index 哈希，供一致性校验）
"$ROOT/scripts/write-build-info.sh" "$UPSTREAM_VER" >/dev/null

# 网关适配层（零依赖单文件 ESM，直接复制）
GW_SRC="$ROOT/packages/opencode-gateway/gateway-proxy.mjs"
[ -f "$GW_SRC" ] || { echo "[build] missing $GW_SRC"; exit 1; }
mkdir -p "$APP/app/server"
cp -f "$GW_SRC" "$APP/app/server/gateway-proxy.mjs"
node --check "$APP/app/server/gateway-proxy.mjs" || { echo "[build] gateway syntax error"; exit 1; }
echo "[build] gateway copied"
# 静态检查（含 i18n 占位符：防止向导出现 ${upgrade.x} 字面量）
"$ROOT/scripts/dev-check.sh" >/dev/null || { echo "[build] dev-check failed (i18n/wizard/script)"; exit 1; }

# 上游一致性元数据 + 门禁
python3 - "$APP" "$ROOT/docs/upstream-baseline.json" <<'PY'
import json,sys,hashlib,os,time
app, base = sys.argv[1], sys.argv[2]
d=json.load(open(base))
binp=os.path.join(app,"app/server/opencode")
sha=hashlib.sha256(open(binp,'rb').read()).hexdigest()
if sha!=d["binarySha256"]:
    raise SystemExit(f"FAIL: binary sha256 {sha} != baseline {d['binarySha256']}")
d["binarySha256"]=sha
d["fpkVersion"]=open(os.path.join(app,"manifest")).read().split("version")[1].split("=")[1].split()[0]
d["builtAt"]=time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
json.dump(d,open(os.path.join(app,"app/server/UPSTREAM-INFO.json"),"w"),ensure_ascii=False,indent=2)
PY
"$ROOT/scripts/verify-upstream-integrity.sh" "$APP/app/server/opencode"

# fnpack
if [ "${1:-}" = "--sign" ]; then
  fnpack build -d "$APP"
else
  fnpack build -d "$APP" --nosign
fi
OUT="$ROOT/${APP##*/}.fpk"
[ -f "$OUT" ] || { echo "[build] fnpack did not produce $OUT"; exit 1; }
NAME="opencode-fnos-x86-v${VERSION}-oc-${UPSTREAM_VER}-unsigned.fpk"
mv -f "$OUT" "$ROOT/dist/$NAME"
"$ROOT/scripts/verify-fpk.sh" "$ROOT/dist/$NAME"
echo "[build] done: dist/$NAME"
