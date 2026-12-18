# 开发与本地构建（Development）

> 适用：OpenCode **2.6.1** / FPK **2.0.3**。2.6.1 起上游 Web UI（Rune/Wasm）内置于上游二进制，无需 Bun 或静态 UI 构建。

## 1. 原则与边界

- **不改上游**：OpenCode 源码/二进制/数据库/UI 文件零修改；仅保留 [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md) 记录的两个打包/适配例外（禁用自更新、网关 HTML 响应注入设置同步脚本）；
- 改动范围：`apps/opencode-fnos/`（manifest/cmd/config/wizard/i18n/app）、`packages/opencode-gateway/`、`scripts/`、`docs/`；
- 每次提交前跑 `./scripts/dev-check.sh`。

## 2. 环境

| 工具 | 版本 | 用途 |
| --- | --- | --- |
| Linux x86_64 | fnOS 或 Debian 系 | 构建/运行 |
| Node.js | 24+ | 网关、构建/校验脚本 |
| fnpack | 1.3.3 | 打包 FPK |
| bash / curl / tar / python3 / openssl | 系统自带 | 脚本与校验 |

fnpack 下载地址：`https://static2.fnnas.com/fnpack/fnpack-1.3.3-linux-amd64`；放到 `PATH` 后 `fnpack --help` 可用。**不再需要 Bun**。

## 3. 从干净 clone 构建

```bash
# 1) 获取上游二进制（下载官方 archive 并按 SHA256SUMS 校验；写入 app/server/BASELINE）
./scripts/fetch-upstream.sh 2.6.1 x64-baseline

# 2) 静态检查 + 组装 + 上游一致性门禁 + fnpack --nosign
./scripts/dev-check.sh
./scripts/build-fpk.sh
# 产物：dist/opencode-fnos-x86-v2.0.3-oc-2.6.1-unsigned.fpk

# 3) 校验
./scripts/verify-fpk.sh dist/opencode-fnos-x86-v2.0.3-oc-2.6.1-unsigned.fpk
```

- 构建会生成 `apps/opencode-fnos/app/server/UPSTREAM-INFO.json`，校验二进制 SHA256 与 `docs/upstream-baseline.json` 一致；
- 仓库不保留 269MB 重复二进制；`build-fpk.sh` 在缺少 `app/server/opencode` 时会尝试从 `sign-build/apps/` 引导；
- 不产生/不打包 `server/ui`（旧静态 UI 路径已废弃）；`verify-fpk.sh` 会拒绝含 `server/ui` 的包。

**签名**（需要 fnOS 开发者私钥，仅维护者）：

```bash
./scripts/build-fpk.sh          # 确保仓库内 app/server/opencode 为 2.6.1
bash sign-build/sign.sh /path/to/developer.key
# 产出 sign-build/opencode-fnos-x86-v2.0.3-oc-2.6.1-signed.fpk
```

## 4. 脚本一览

| 脚本 | 作用 |
| --- | --- |
| `scripts/dev-check.sh` | shell/JSON/manifest/i18n 占位符/文档链接 静态检查 |
| `scripts/fetch-upstream.sh` | 下载官方 archive 二进制并校验 `SHA256SUMS`，写入 `BASELINE` |
| `scripts/build-fpk.sh` | 组装（无静态 UI）、生成元数据、一致性校验、`fnpack build --nosign`、`verify-fpk` |
| `scripts/verify-upstream-integrity.sh` | 校验二进制 SHA256/版本、归档哈希字段、BASELINE、无 `server/ui`、无 patch/上游源码副本 |
| `scripts/verify-fpk.sh` | 校验 FPK 成员、体积、无 `server/ui`、包内二进制哈希、`UPSTREAM-INFO.json`、网关特性、签名状态 |
| `scripts/clean.sh` | 清理旧包/临时文件；`--all` 移除仓库内二进制（可从 sign-build 引导） |

已移除：`build-ui.sh`、`fetch-upstream-source.sh`、`write-build-info.sh`（2.6.1 起上游不复存在 `packages/app` 静态 UI 构建）。

## 5. 本地联调（不安装到应用中心）

> ⚠️ **极其重要**：本机（开发机）上可能同时运行着 DSH / fnOS 生命周期环境；继承的 `GATEWAY_SOCKET`、`TRIM_*` 等环境变量可能指向其他应用。
> **务必用 `env -i` 启动测试网关并显式指定临时 `GATEWAY_SOCKET`**，否则可能 unlink/占用其他应用的 `app.sock`！

```bash
# 临时隔离目录 + 密码
T=/tmp/gw-open; rm -rf $T; mkdir -p $T/{target,data,etc,tmp,home,.config,.local/share,.cache,.state}
echo -n test123 > $T/etc/pwd; chmod 600 $T/etc/pwd
# 拷贝已校验的二进制与网关（或从仓库 app/server 取）
cp -f apps/opencode-fnos/app/server/opencode $T/target/opencode
cp -f packages/opencode-gateway/gateway-proxy.mjs $T/target/gateway-proxy.mjs

env -i PATH=/var/apps/nodejs_v24/target/bin:/usr/local/bin:/usr/bin:/bin \
  HOME=$T/home TMPDIR=$T/tmp \
  GATEWAY_SOCKET=$T/target/app.sock GATEWAY_PREFIX=/app/opencode-fnos GATEWAY_DEBUG_TCP=8117 \
  OPENCODE_UPSTREAM=127.0.0.1:4332 OPENCODE_PASSWORD_FILE=$T/etc/pwd \
  OPENCODE_BIN=$T/target/opencode OPENCODE_UPSTREAM_VERSION=2.6.1 GATEWAY_VERSION=2.0.3 \
  TRIM_PKGVAR=$T/data TRIM_PKGTMP=$T/tmp \
  XDG_CONFIG_HOME=$T/.config XDG_DATA_HOME=$T/.local/share XDG_STATE_HOME=$T/.state XDG_CACHE_HOME=$T/.cache \
  nohup /var/apps/nodejs_v24/target/bin/node $T/target/gateway-proxy.mjs > $T/gw.out 2>&1 &
```

浏览器验证：使用支持 JSPI 的 Chromium（本机可用 Playwright Chromium 1259/Chrome 160）打开 `http://127.0.0.1:8117/app/opencode-fnos/`；请求需带 `X-Trim-Isadmin: true`（可用 CDP `Network.setExtraHTTPHeaders`/调试时 `GATEWAY_DEV_BYPASS_ADMIN=1`）与 `X-Trim-Userid`。

```bash
# 基本断言
curl -s http://127.0.0.1:8117/app/opencode-fnos/__gateway/health
curl -s -H 'X-Trim-Isadmin: true' http://127.0.0.1:8117/app/opencode-fnos/api/info
curl -sI -H 'X-Trim-Isadmin: true' http://127.0.0.1:8117/app/opencode-fnos | grep -iE 'HTTP/|location'
curl -s -H 'X-Trim-Isadmin: true' http://127.0.0.1:8117/app/opencode-fnos/ | grep -o 'ui-settings-bootstrap.js'
```

设置同步测试（v2.0.2 / 2.6.1）：
- 在 `127.0.0.1` 页面设置 `localStorage['opencode.global.dat:theme'] = JSON.stringify('dark')`，等待 >2s 上传；换 `localhost` 打开应恢复且 `document.documentElement.dataset.scheme === 'dark'`；
- 清空 `localStorage` 后重载应恢复（空状态防误清）；
- 旧迁移：以只有裸 `settings.v3` 的快照（可用 `__gateway/ui-settings` PUT 写入，另起 UID）在新 origin 加载，应生成 `opencode.global.dat:settings.v3` 并被同步；
- 记录见 [VALIDATION.md](VALIDATION.md)。

**同源凭据 shim（2.0.1，必须回归）**：上游 2.6.1 Rune UI 的同源 API `fetch` 默认 `credentials: "omit"`；fnOS 统一网关依赖 NAS 会话 Cookie 注入 `X-Trim-*`。本地可搭一个“仅当请求带 `fnos_session=1` Cookie 时才添加 `X-Trim-Isadmin/Userid` 头”的模拟网关（反向代理到本网关），浏览器先设置该 Cookie，再打开应用：
- 未修复：API 请求无 Cookie → 模拟网关 401/本网关 403 → UI 显示 `Unable to connect / 无法连接到 OpenCode`；
- 修复后：页面注入脚本执行 `window.__FNOS_UI_CREDENTIAL_SHIM__ === true`；同源 API/WS 带 Cookie → 200，UI 完整加载。
- 注意服务 Worker 的预缓存请求在模拟网关下仍可能 401（不影响主界面；真实 fnOS 由平台 Cookie 策略决定）。

**设置保存 CSRF / Host 改写回归（2.0.2，必须测试）**：真实 fnOS 的 nginx 对 `/app/` 设置 `Host $host`（端口被去掉），`trim_http_cgi` 还可能改写 Host；本地测试网关时应模拟这点：
- 模拟前置网关把 Host 改成不带端口（如 `127.0.0.1:8130` → `127.0.0.1`），并仅在 Cookie 存在时注入 `X-Trim-Isadmin/Userid`；
- 浏览器用两个不同 origin（如 `http://127.0.0.1:8130` 与 `http://localhost:8130`）打开；在 A 切换设置，网关日志应出现 `ui settings saved`，`PKGVAR/settings/ui-<uid>.json` 生成；在 B 打开应 `window.__FNOS_UI_SYNC__.applied === true` 且偏好一致；
- 直接向 `PUT /__gateway/ui-settings` 发送 `Origin: http://evil.example` + `Sec-Fetch-Site: cross-site` 应 403；发送 `Origin`/`Host` 不同但带 `X-Fnos-Adapter: ui-sync`（脚本会带）应 200；无 Origin 的 CLI 管理员请求应 200；跨站请求会记录 `cross-origin ui-settings rejected` WARN；
- 遗留 dirty 老数据：预置 `fnos.ui-sync.meta={"dirty":true,"dirtyAt":0}` + 旧 `settings.v3`，存在更新的 NAS 快照时，加载应 `applied=true` 并以快照为准。

**会话媒体 / session_asset（2.0.3，必须回归）**：网关启动上游时默认注入 `OPENCODE_CONFIG_CONTENT={"update":"disable","experimental":{"session_asset":true}}`。
- 本地 API 验证：`POST /api/session` 创建会话后 `GET /api/experimental/session/<id>/asset` 应返回 200（未启用时为 503 “Session assets are off. Turn on the session_asset flag.”）；
- 网关验证（2.0.3）：上面同一请求经 `/app/opencode-fnos` 返回 200；子进程环境中的 `OPENCODE_CONFIG_CONTENT` 包含 `experimental.session_asset=true`；
- 浏览器 UI 验证：含图片/视频/音频/文档的会话打开右侧 Media 面板应能列出媒体；若面板仍空，确认会话有媒体，并可按需在 设置 → 实验 中开启“时间线中的媒体”。

## 6. 代码地图

```text
packages/opencode-gateway/gateway-proxy.mjs   # 单文件零依赖网关：上游 UI/API 反代、WS/SSE、设置同步桥、守护
apps/opencode-fnos/cmd/                       # 9 个 fnOS 生命周期脚本
apps/opencode-fnos/wizard/ + i18n/            # 安装/配置/升级/卸载向导（仅说明 + 卸载数据选项）
apps/opencode-fnos/manifest, config/, app/ui/ # FPK 元数据与网关入口
scripts/                                      # 下载/构建/校验/清理
docs/                                         # 架构/状态/安全/设置/验证/上架
```

## 7. 约定

- `cmd/*` 可执行；失败写 `TRIM_TEMP_LOGFILE` 并非 0 退出；`status` 运行=0/未运行=3；
- 端口自动管理（默认 4096，占用自动切换），安装/配置/升级/重装保留已有值；
- 权限/模型使用 OpenCode 原生能力；不注入自定义权限/凭据；
- 上游升级：更新 `docs/upstream-baseline.json`、`manifest` 版本/changelog、`BASELINE`、README/STATUS/CHANGELOG，重新构建/签名并跑完整真机验证与浏览器兼容性检查；
- 提交前 `git diff` 只包含允许范围；不提交构建产物与敏感信息；
- 浏览器验证必须用支持 JSPI 的浏览器（见用户手册；本项目开发机 Chromium 1259 = Chrome 160 已验证）。

## 8. 排查

| 现象 | 检查 |
| --- | --- |
| 应用启动失败 | `PKGVAR/logs/gateway.log`、应用中心事件、`TRIM_TEMP_LOGFILE` |
| 网关 403 | `X-Trim-Isadmin` 是否由 fnOS 网关注入；入口是否管理员 |
| 应用中心“异常退出” | `cmd/main status` 返回码、`gateway.pid`/`app.sock` |
| 打开 UI 显示 Update your browser | 浏览器不支持 JSPI（Chrome/Edge 137+、Firefox 153+、Safari 27+）——上游 2.6.1 要求 |
| 显示「无法连接到 OpenCode … 没有响应」 | 2.0.0 已知问题：同源 API fetch 未带 fnOS 会话 Cookie → 401/403；升级 2.0.1（`__FNOS_UI_CREDENTIAL_SHIM__`）并确认 fnOS 会话有效 |
| 页面/资源 404 | 是否通过 `/app/opencode-fnos/`（含尾斜杠）访问；网关是否把 UI 路径代理到上游；`gateway.log` 错误 |
| 中文文件名 500 | 是否旧网关；当前路径已按段 percent-encode |
| 设置未恢复 / 两个网址各管各的 | 2.0.1 已知问题（Host 改写导致保存 403）；升级 2.0.2。仍复现时看 gateway.log 的 `cross-origin ui-settings rejected` 记录与 `/__gateway/diagnostics` 的 `settingsSync` 快照；确认修改等待 >1.5s；窗口/标签状态不参与同步；见 SETTINGS-PERSISTENCE.md |
| 读不到 `/vol1` | 授权目录/重启/diagnostics `authorizedDirectories.readable` |
| 会话媒体面板报 `session_asset` / 无法加载会话媒体 | OpenCode 2.6.1 会话资产索引默认关闭；升级 2.0.3（启动配置已启用 `experimental.session_asset`）；可用 `GET /api/experimental/session/<id>/asset` 验证 200；时间线媒体显示另需 设置 → 实验 → 时间线中的媒体 |
