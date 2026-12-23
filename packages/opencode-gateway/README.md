# @fnos-opencode/opencode-gateway

fnOS 统一网关适配层（单文件零依赖 ESM）。源文件：`gateway-proxy.mjs`；构建时由 `scripts/build-fpk.sh` 复制到 `apps/opencode-fnos/app/server/gateway-proxy.mjs`，随 FPK 分发。

> 自 OpenCode **2.6.1** 起，上游 Web UI（Rune，Wasm）内置于上游二进制并由 `opencode serve` 自带提供；2.6.4+ 使用标准 async WebAssembly（最低 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI）；
> 网关**不再托管静态 UI**，也不依赖 `OPENCODE_UI_DIR`；所有 UI 路径与 API 均按 `/app/opencode-fnos` 前缀反代到上游。

## 职责

| 能力 | 说明 |
| --- | --- |
| 上游 UI/API 反代 | 非本地路径（含 `/boot.js`、`app_bg.wasm`、`snippets/*`、`sw.js`、`/api/*`、WebSocket）统一反代到 `127.0.0.1:${port}`；保留上游 CSP/压缩/缓存头；HTML 强制 identity 便于注入，静态资源透传浏览器 `Accept-Encoding` |
| 挂载路径 | `GET /app/opencode-fnos`（无尾斜杠）→ 308 重定向到 `/app/opencode-fnos/`，保证上游相对 URL（`boot.js` 等）正确解析 |
| 设置同步桥 | 在**代理返回的 HTML 响应**中注入同源 `<script src="…/__gateway/ui-settings-bootstrap.js">`（不改磁盘/包内任何上游文件）；启动前从 NAS 按用户快照恢复 UI 偏好，运行中自动回写；`PUT /__gateway/ui-settings` 管理员 + 同源 + 合并写入；`/__gateway/ui-settings-bootstrap.js` 动态返回快照 |
| 会话媒体实验开关（2.0.3） | 默认 `OPENCODE_CONFIG_CONTENT` 增加 `experimental.session_asset:true`，修复上游 2.6.1 会话媒体面板 `session_asset` 503；纯上游官方配置项 |
| 设置写入同源校验（2.0.2） | fnOS 网关会改写 Host（`Host $host` 丢端口）；`PUT /__gateway/ui-settings`、`POST /__gateway/restart` 接受 `Sec-Fetch-Site: same-origin`、脚本的 `X-Fnos-Adapter` 头（跨源需 CORS 预检而网关不授权）、或 Origin/Referer 同源且 Referer 在应用前缀下；跨站/同站异源 403 并记录 WARN |
| 同源凭据（2.6.3 原生） | 上游 2.6.3 起 Rune Web UI 原生发送 `credentials: same-origin`（#72149）；2.1.0 已移除 2.0.1 的 `window.fetch` shim（无 `__FNOS_UI_CREDENTIAL_SHIM__`）；网关仅保留设置同步与 `X-Fnos-Adapter` 写入校验头 |
| 同步范围 | `settings.v*`（含旧版裸键，供上游 2.6.x 迁移）、`opencode-color-scheme`、`opencode.global.dat:*`（排除 `server`、`tips.queue`、`prompt-history.v1`、`home.servers`、`plugin.*`、`command.catalog.*`、`rune.launch.*`）；不输入 `opencode.settings:*`、`opencode.window.*`、`opencode.tabs.live.*` |
| 认证 | 对上游所有请求（含 WS upgrade 与 UI 资源）注入 `Authorization: Basic base64("opencode:"+密码)`；浏览器不接触密码 |
| 管理员 | `X-Trim-Isadmin: true` 才放行（`/__gateway/health` 除外）；重复/异常身份头拒绝；非管理员返回中文 403 |
| 长连接 | WS upgrade 独立处理（允许非 `/__gateway/*` 路径）；SSE `x-accel-buffering: no` + `cache-control: no-transform` + 15s 心跳 |
| 本地路由 | `/__gateway/{about,health,diagnostics,restart,ui-settings,ui-settings-bootstrap.js,settings-backup}` |
| 守护 | 拉起并守护 `opencode serve`；指数退避 1→30s、最多 5 次；失败/重启中 HTML 返回恢复页（自动刷新+重启按钮） |
| 安全 | 路径解码+normalize，拒绝 `..`/反斜杠/NUL；子进程剔除 `TRIM_*`/`wizard_*`；日志 5MB 轮转；优雅关闭 |

## 环境变量

| 变量 | 必需 | 说明 |
| --- | --- | --- |
| `GATEWAY_SOCKET` | 生产 | Unix Socket 路径（如 `${TRIM_APPDEST}/app.sock`）；本地测试务必指定隔离路径，避免与 DSH 等应用冲突 |
| `GATEWAY_DEBUG_TCP` | 开发 | 仅本地调试的 TCP 端口（127.0.0.1） |
| `GATEWAY_PREFIX` | 是 | `/app/opencode-fnos` |
| `OPENCODE_UPSTREAM` | 是 | `127.0.0.1:4096`（显式端口） |
| `OPENCODE_PASSWORD_FILE` | 是 | 0600 密码文件 |
| `OPENCODE_BIN` | 是 | `opencode` 二进制（2.6.1+） |
| `TRIM_PKGVAR` / `TRIM_PKGTMP` | 是 | 日志/workspace/设置快照/tmp |
| `GATEWAY_OPENCODE_CONFIG` | 否 | 覆盖 `OPENCODE_CONFIG_CONTENT`（默认 `{"update":"disable","experimental":{"session_asset":true}}`；2.0.3 起启用会话资产实验开关；上游 2.6.x 默认关闭） |
| `GATEWAY_AUTHORIZED_PATHS` | 否 | `:` 分隔的授权目录（用于诊断与 `PROJECT-PATHS.md`） |
| `GATEWAY_DEV_BYPASS_ADMIN` | 否 | `1` 仅本地调试时跳过管理员校验 |
| `GATEWAY_SSE_KEEPALIVE_MS` / `GATEWAY_MAX_RESTARTS` | 否 | 调参 |

## 本地验证（务必使用隔离 GATEWAY_SOCKET）

```bash
mkdir -p /tmp/gw/{target,data,etc,tmp,home} && echo -n test123 > /tmp/gw/etc/pwd && chmod 600 /tmp/gw/etc/pwd
env -i PATH=/var/apps/nodejs_v24/target/bin:/usr/bin:/bin HOME=/tmp/gw/home TMPDIR=/tmp/gw/tmp \
  GATEWAY_SOCKET=/tmp/gw/target/app.sock GATEWAY_PREFIX=/app/opencode-fnos GATEWAY_DEBUG_TCP=8096 \
  OPENCODE_UPSTREAM=127.0.0.1:4199 OPENCODE_PASSWORD_FILE=/tmp/gw/etc/pwd \
  OPENCODE_BIN=/path/to/opencode TRIM_PKGVAR=/tmp/gw/data TRIM_PKGTMP=/tmp/gw/tmp \
  /var/apps/nodejs_v24/target/bin/node gateway-proxy.mjs
# 断言
curl -s http://127.0.0.1:8096/app/opencode-fnos/__gateway/health
curl -s -H 'X-Trim-Isadmin: true' http://127.0.0.1:8096/app/opencode-fnos/api/info
curl -sI -H 'X-Trim-Isadmin: true' http://127.0.0.1:8096/app/opencode-fnos | grep -i location
```

> ⚠️ 切勿在未显式设置 `GATEWAY_SOCKET` 的情况下从带 fnOS/DSH 环境变量的 shell 启动测试网关：可能占用其他应用的 `app.sock`。

## 已验证（OpenCode 2.6.7 / FPK 2.6.7，2026-12-23）

- 经网关反代加载 Rune UI：`/app/opencode-fnos/` HTML 注入脚本、`boot.js`/`app_bg.wasm`/`snippets`/`sw.js` 正常，无控制台/CSP/资源错误；`app.js`/Wasm 正常启动；
- 2.6.7 回归：隔离网关 + Chromium 1255 CDP 双 origin：A（`127.0.0.1`）64 个应用请求、B（`localhost`）56 个应用请求，无 4xx/5xx、0 console 错误；Service Worker 安装并 `activated`；B 打开 `applied=true`，自定义同步键与 `settings.v3` 均从 NAS 快照恢复；
- 2.6.7 隔离网关：`/__gateway/health` 正常；设置快照 0600；显式跨站 Origin 403（集成测试）；
- 设置同步（历史回归，2.0.2/2.6.5）：`127.0.0.1` 写入设置 → 换 `localhost` 自动恢复；清空 localStorage 重载恢复；`settings.v3`（2.5.1 裸键）被上游迁移到 `opencode.global.dat:settings.v3` 并被同步；模拟 fnOS 网关 + Chromium 160 时 B `applied=true`，两开关一致；
- 同源凭据（2.6.3+ 原生，2.1.0+）：模拟 fnOS 网关（Cookie 门控 + Host 去端口）+ Chromium 1255：2.6.5 历史验证 447 个请求全部 `cookie=true`、0 失败；页面/API/WS 正常，无凭据 shim；
- 2.6.5-1 加固（2.6.7 保留）：写请求/WS 同源校验、Referer 修复、重复头拒绝、NAS Cookie/伪造转发头剥离、并发 restart 互斥、设置并发写、日志轮转；2.6.5-1 时为 13 项集成测试，2.6.6-2 增至 14 项（见 `tests/gateway/`）；
- 管理员/跨站校验、健康检查、中文文件名、回环监听等见 `docs/VALIDATION.md`。
