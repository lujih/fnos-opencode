# @fnos-opencode/opencode-gateway

fnOS 统一网关适配层（D1–D11，已实现单文件零依赖 ESM）。源文件：`gateway-proxy.mjs`；构建时由 `scripts/build-fpk.sh` 复制到 `apps/opencode-fnos/app/server/gateway-proxy.mjs`，随 FPK 分发。

## 职责

| 能力 | 说明 |
| --- | --- |
| 静态托管 | `--base=/app/opencode-fnos/` 构建的 Web UI；`_assets/*` 一年 immutable；`index.html` no-cache + CSP（自动计算内联主题脚本 sha256）；SPA fallback；`sw.js`/`registerSW.js` 返回 no-op |
| 反代 | `/api/*`、`/auth/*`、`/openapi.json` → `127.0.0.1:${port}`；流式请求/响应、Range 透传、上游 `accept-encoding: identity` |
| 认证 | 对上游所有请求（含 WS upgrade）注入 `Authorization: Basic base64("opencode:"+密码)`；密码只从 `$TRIM_PKGETC/opencode.password` 读取 |
| 管理员 | `X-Trim-Isadmin: true` 才放行；重复/异常身份头拒绝；非管理员返回中文 403 页 |
| 长连接 | WS upgrade 独立处理；SSE `x-accel-buffering: no` + `cache-control: no-transform` + 15s 心跳 |
| 本地路由 | `GET /__gateway/about`、`GET /__gateway/health`、`POST /__gateway/restart`（管理员） |
| 守护 | 拉起并守护 `opencode serve`；指数退避 1→30s、最多 5 次；失败/重启中返回恢复页（自动刷新+重启按钮） |
| 安全 | 路径解码+normalize，拒绝 `..`/反斜杠/NUL；未知路径 SPA 回退；不新增对外端口 |

## 环境变量

| 变量 | 必需 | 说明 |
| --- | --- | --- |
| `GATEWAY_SOCKET` | 生产 | Unix Socket 路径（如 `${TRIM_APPDEST}/app.sock`） |
| `GATEWAY_DEBUG_TCP` | 开发 | 仅本地调试的 TCP 端口（127.0.0.1） |
| `GATEWAY_PREFIX` | 是 | `/app/opencode-fnos` |
| `OPENCODE_UPSTREAM` | 是 | `127.0.0.1:4096`（显式端口） |
| `OPENCODE_PASSWORD_FILE` | 是 | 0600 密码文件 |
| `OPENCODE_UI_DIR` | 是 | UI dist 目录 |
| `OPENCODE_BIN` | 是 | `opencode` 二进制 |
| `TRIM_PKGVAR` / `TRIM_PKGTMP` | 是 | 日志/workspace/tmp |
| `GATEWAY_OPENCODE_CONFIG` | 否 | 覆盖 `OPENCODE_CONFIG_CONTENT`（JSON 字符串） |
| `GATEWAY_AUTHORIZED_PATHS` | 否 | `:` 分隔的授权目录（生成 `external_directory` allow 规则） |
| `GATEWAY_DEV_BYPASS_ADMIN` | 否 | `1` 仅本地调试时跳过管理员校验 |
| `GATEWAY_SSE_KEEPALIVE_MS` / `GATEWAY_MAX_RESTARTS` | 否 | 调参 |

## 本地验证

```bash
# 1) 准备隔离目录与密码
mkdir -p /tmp/gw/{target,data/workspace,etc} && echo -n test123 > /tmp/gw/etc/pwd && chmod 600 /tmp/gw/etc/pwd
# 2) 启动（需已构建好的 UI dist 与上游二进制）
GATEWAY_SOCKET=/tmp/gw/target/app.sock GATEWAY_PREFIX=/app/opencode-fnos \
OPENCODE_UPSTREAM=127.0.0.1:4199 OPENCODE_PASSWORD_FILE=/tmp/gw/etc/pwd \
OPENCODE_UI_DIR=/path/to/dist OPENCODE_BIN=/path/to/opencode \
TRIM_PKGVAR=/tmp/gw/data GATEWAY_DEBUG_TCP=8096 GATEWAY_DEV_BYPASS_ADMIN=1 \
node gateway-proxy.mjs
# 3) 断言
curl -s http://127.0.0.1:8096/app/opencode-fnos/__gateway/health
curl -s http://127.0.0.1:8096/app/opencode-fnos/api/info
curl -s --unix-socket /tmp/gw/target/app.sock -H 'X-Trim-Isadmin: true' http://localhost/app/opencode-fnos/api/info
```

## 已验证（2026-12-11，本机）

- 生产形态（Unix Socket + `X-Trim-Isadmin`）：index 200、api/info 200、非管理员 403、health/about 正常、SSE `text/event-stream` + `x-accel-buffering: no`、WS upgrade 已转发（上游返回 400 属预期：测试 ticket 无效）。
- 完整生命周期（`cmd/install_callback` → `cmd/main start/status/stop`）：启动就绪、status 0/3 正确、socket 清理、无残留进程。
- 无头 Chrome 通过网关渲染：`/app/opencode-fnos/` DOM 164,852 B（New session/Settings）、`/settings` 190,116 B，无 CSP/资源错误。
