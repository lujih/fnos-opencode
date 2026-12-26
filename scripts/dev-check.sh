#!/bin/bash
# 本地静态检查（CI 与本地同口径）
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/apps/opencode-fnos"
FAIL=0
chk(){ if "$@" >/dev/null 2>&1; then echo "OK   $*"; else echo "FAIL $*"; FAIL=1; fi }

echo '== shell syntax =='
for f in "$APP"/cmd/* "$ROOT"/scripts/*.sh "$ROOT"/sign-build/*.sh "$ROOT"/tests/scripts/*.sh; do
  if bash -n "$f" 2>/dev/null; then echo "OK   $(basename "$f")"; else echo "FAIL $f"; FAIL=1; fi
done
echo '== shellcheck =='
if ! command -v shellcheck >/dev/null 2>&1; then
  echo 'SKIP shellcheck (not installed)'
elif OUT="$(shellcheck --severity=warning -f gcc "$APP"/cmd/* "$ROOT"/scripts/*.sh "$ROOT"/sign-build/*.sh "$ROOT"/tests/scripts/*.sh "$ROOT"/tests/lifecycle/*.sh 2>&1)"; then
  echo 'OK   shellcheck (warnings+)'
else
  echo 'FAIL shellcheck'; echo "$OUT" | tail -20; FAIL=1
fi
echo '== JSON =='
python3 - "$APP" <<'PY' || FAIL=1
import json,sys,glob,os
app=sys.argv[1]
files=[os.path.join(app,'config','privilege'), os.path.join(app,'config','resource'), os.path.join(app,'app','ui','config')]
files+=glob.glob(os.path.join(app,'wizard','*'))
for f in files:
    json.load(open(f,encoding='utf-8'))
print('OK   json files:',len(files))
PY
echo '== manifest =='
grep -q '^appname *= *opencode-fnos$' "$APP/manifest" && echo 'OK   appname' || { echo 'FAIL appname'; FAIL=1; }
grep -qE '^version *= *[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z][0-9A-Za-z.-]*)?$' "$APP/manifest" && echo 'OK   version' || { echo 'FAIL version'; FAIL=1; }
grep -q '^platform *= *x86$' "$APP/manifest" && echo 'OK   platform' || { echo 'FAIL platform'; FAIL=1; }
python3 - "$APP" "$ROOT/docs/upstream-baseline.json" <<'PY' || FAIL=1
import sys,re,json,os
app=sys.argv[1]; base=json.load(open(sys.argv[2]))
txt=open(app+'/manifest').read()
def fld(name):
    m=re.search(r'^'+re.escape(name)+r'\s*=\s*(.+)$',txt,re.M)
    assert m, f'manifest missing {name}'
    return m.group(1).strip()
ver=fld('version'); up=base['upstream']
assert ver.split('-',1)[0]==up, f'app version {ver} must be based on upstream {up}'
assert fld('maintainer_url')=='https://github.com/anomalyco/opencode', 'maintainer_url must point to upstream OpenCode repo'
assert fld('distributor_url')=='https://github.com/lujih/fnos-opencode', 'distributor_url must point to publisher repo'
pkg=json.load(open(os.path.join(app,'..','..','packages','opencode-gateway','package.json'),encoding='utf-8'))
assert pkg.get('version')==ver, f'gateway package.json version {pkg.get("version")} != manifest {ver}'
print(f'OK   version {ver} based on upstream, developer/publisher links and gateway package version')
PY
echo '== i18n =='
[ -f "$APP/i18n/en-US" ] && echo 'OK   en-US' || { echo 'FAIL en-US'; FAIL=1; }
[ -f "$APP/i18n/zh-CN" ] && echo 'OK   zh-CN' || { echo 'FAIL zh-CN'; FAIL=1; }
echo '== i18n placeholders =='
python3 - "$APP" <<'PY' || FAIL=1
import json,sys,glob,os,re
app=sys.argv[1]
def parse_i18n(p):
    d={}; cur=None
    for line in open(p,encoding='utf-8'):
        line=line.strip()
        if not line or line.startswith('#'): continue
        m=re.match(r'^\[(.+)\]$',line)
        if m: cur=m.group(1); d.setdefault(cur,{}); continue
        m=re.match(r'^([A-Za-z0-9_]+)="(.*)"$',line)
        if m and cur: d[cur][m.group(1)]=m.group(2)
    return d
missing=[]
for loc in ('zh-CN','en-US'):
    d=parse_i18n(os.path.join(app,'i18n',loc))
    files=[os.path.join(app,'manifest')]+glob.glob(os.path.join(app,'wizard','*'))
    for f in files:
        text=open(f,encoding='utf-8').read()
        for sec,key in re.findall(r'\$\{([A-Za-z0-9_]+)\.([A-Za-z0-9_]+)\}',text):
            if key not in d.get(sec,{}):
                missing.append(f'{loc}:{os.path.basename(f)}: ${{{sec}.{key}}}')
if missing:
    print('FAIL missing i18n placeholders:'); [print('  ',m) for m in missing]; sys.exit(1)
print('OK   all wizard/manifest i18n placeholders resolve (zh-CN/en-US)')
PY
echo '== docs links =='
python3 - "$ROOT" <<'PY' || FAIL=1
import re,sys,os,glob
root=sys.argv[1]
bad=[]
for f in glob.glob(os.path.join(root,'docs','*.md'))+[os.path.join(root,'README.md')]:
    text=open(f,encoding='utf-8').read()
    for link in re.findall(r'\]\(([^)#]+?)(?:#[^)]*)?\)',text):
        link=link.strip('<>')
        if link.startswith(('http','mailto:','#')): continue
        target=os.path.normpath(os.path.join(os.path.dirname(f),link))
        if not os.path.exists(target): bad.append(f'{os.path.relpath(f,root)} -> {link}')
if bad:
    print('FAIL missing doc links:'); [print('  ',b) for b in bad]; sys.exit(1)
print('OK   docs links resolve')
PY
echo '== entry id =='  
grep -q 'opencode-fnos.Application' "$APP/app/ui/config" && echo 'OK   entry id' || { echo 'FAIL entry id'; FAIL=1; }
grep -q 'opencode-fnos.Application' "$APP/manifest" && echo 'OK   desktop_applaunchname' || { echo 'FAIL desktop_applaunchname'; FAIL=1; }
echo '== script regression =='
if OUT="$(bash "$ROOT/tests/scripts/clean.test.sh" 2>&1)"; then
  echo 'OK   clean.sh regression (signed 保护/版本校验/删除)'
else
  echo 'FAIL clean.sh regression'; echo "$OUT" | tail -20; FAIL=1
fi
echo '== lifecycle regression =='
if OUT="$(bash "$ROOT/tests/lifecycle/lifecycle.test.sh" 2>&1)"; then
  echo 'OK   lifecycle regression (install/upgrade/uninstall/stop)'
else
  echo 'FAIL lifecycle regression'; echo "$OUT" | tail -20; FAIL=1
fi
echo '== fix-stuck regression =='
if OUT="$(bash "$ROOT/tests/scripts/fix-stuck.test.sh" 2>&1)"; then
  echo 'OK   fix-stuck-subagents regression (DB 残留 running 修复/幂等/结构不符中止)'
else
  echo 'FAIL fix-stuck regression'; echo "$OUT" | tail -20; FAIL=1
fi
if OUT="$(bash "$ROOT/tests/scripts/prune-old.test.sh" 2>&1)"; then
  echo 'OK   prune-old regression (旧版本自动清理/缺版本中止)'
else
  echo 'FAIL prune-old regression'; echo "$OUT" | tail -20; FAIL=1
fi
echo '== docs consistency =='
if ! command -v node >/dev/null 2>&1; then
  echo 'SKIP docs consistency (node not found)'
elif OUT="$(node --test "$ROOT/tests/docs/consistency.test.mjs" 2>&1)"; then
  echo 'OK   docs consistency (version/hashes/links)'
else
  echo 'FAIL docs consistency'; echo "$OUT" | tail -30; FAIL=1
fi
echo '== e2e (headless Chromium) =='
if ! command -v node >/dev/null 2>&1; then
  echo 'SKIP e2e (node not found)'
elif [ -z "${CHROME:-}" ] || [ ! -x "$CHROME" ]; then
  echo 'SKIP e2e (set CHROME=/path/to/chrome to run tests/e2e/ui-settings-sync.mjs)'
elif OUT="$(node "$ROOT/tests/e2e/ui-settings-sync.mjs" 2>&1)"; then
  echo 'OK   e2e ui settings sync'
else
  echo 'FAIL e2e ui settings sync'; echo "$OUT" | tail -30; FAIL=1
fi
if command -v node >/dev/null 2>&1 && [ -n "${CHROME:-}" ] && [ -x "$CHROME" ]; then
  if OUT="$(node "$ROOT/tests/e2e/ui-settings-sync-real.mjs" 2>&1)"; then
    echo "OK   e2e real-upstream settings sync ($(echo "$OUT" | grep -c '^ok' ) checks)"
  else
    echo 'FAIL e2e real-upstream settings sync'; echo "$OUT" | tail -30; FAIL=1
  fi
fi
exit $FAIL
