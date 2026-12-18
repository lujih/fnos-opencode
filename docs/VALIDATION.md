# 验证记录（v2.0.3 / OpenCode 2.6.1，2026-12-18）

> 环境：fnOS 1.2.1202 x86；Node 24（`/var/apps/nodejs_v24/target/bin/node`）；OpenCode 官方 2.6.1 二进制；本地联调使用隔离临时目录（`env -i` + 显式临时 `GATEWAY_SOCKET`）。旧版逐次记录已归档为 git 历史，本文件只保留当前版本有效证据。
> 浏览器：Chromium 1259（Chrome for Testing 160，支持 Wasm JSPI），headless；经网关 `/app/opencode-fnos/` 访问。

## 1. 上游基线与官方校验（2.6.1）

| 项 | 结果 |
| --- | --- |
| 官方 Release | `v2.6.1`（2026-12-17T12:59:06Z；资产 25 个） |
| 官方归档 | `opencode-linux-x64-baseline.tar.gz`，128,270,828 B |
| 官方 `SHA256SUMS` | 归档 SHA256 `90802c57ae6c1aab322744314812c9ca4c9aee5ea994d3f79d55d48036e5ea02`；下载后 `sha256sum` 一致 |
| 解包二进制 | `opencode` 269,441,200 B；SHA256 `25c545e46011ddbed9db0bd66c6fd5da406548572e51c74e4b918ed1f02761e6`；`--version` = `opencode v2.6.1` |
| npm 对照 | `@opencode/cli-linux-x64@2.6.1` 与 `@opencode/cli-linux-x64-baseline@2.6.1` 包内二进制哈希与官方归档解包二进制**完全一致** |
| 上游结构变化 | 2.6.1 无 `packages/app` 静态 UI 构建；Rune Web UI 由 `packages/desktop` 构建并内置于二进制；由 `opencode serve` 自带提供 |

> 参考：2.5.1 时 npm 二进制同样与官方归档二进制一致（历史方法验证）；2.6.1 继续以官方归档为准。

## 2. 构建/打包门禁（v2.0.0）

| 项 | 结果 |
| --- | --- |
| `scripts/dev-check.sh` | shell 语法、JSON、manifest、i18n 占位符、文档链接全部 OK |
| `scripts/verify-upstream-integrity.sh` | `[integrity] OK: opencode 2.6.1 sha256=25c545e4… (upstream 2.6.1, archive 90802c57…, UI upstream-bundled via gateway proxy)` |
| `scripts/build-fpk.sh` | 成功（`fnpack build --nosign`；不再有 UI 构建步骤）；产物 **130,538,891 B**（~124.5 MiB，低于 150 MiB 告警阈值） |
| `scripts/verify-fpk.sh`（v2.0.3 unsigned） | 成员/体积/不含 `server/ui`/包内二进制 SHA256/`UPSTREAM-INFO.json`/网关特性全部通过 |
| FPK 内容 | `apps/opencode-fnos/app/server/{opencode,gateway-proxy.mjs,UPSTREAM-INFO.json,BASELINE}`；无 `server/ui` |
| unsigned 包 | `dist/opencode-fnos-x86-v2.0.3-oc-2.6.1-unsigned.fpk`，130,538,891 B，SHA256 `a69da886f3d163731878a2d27c61f56f9d3730b8204b1c8583eeb52af2950e1a` |
| 签名包 | 待维护者 Root 执行 `sign-build/sign.sh` 生成（预期 `sign-build/opencode-fnos-x86-v2.0.3-oc-2.6.1-signed.fpk`） |

## 3. 网关反代 2.6.1 内置 UI（Chromium 160 / headless）

| 场景 | 结果 |
| --- | --- |
| 无管理员头访问 `/app/opencode-fnos/` | 403（仅管理员） |
| 管理员访问 `/app/opencode-fnos`（无尾斜杠） | **308** → `/app/opencode-fnos/` |
| `GET /app/opencode-fnos/` | 200；HTML 中已注入 `<script src="/app/opencode-fnos/__gateway/ui-settings-bootstrap.js"></script>`（位于 `<html lang="en">` 后、`boot.js` 前）；上游 CSP 原样保留；`content-length` 重算（14,554 vs 原 14,475 B 左右）；无 ETag |
| `GET /app/opencode-fnos/boot.js` | 200；`text/javascript`；69,403 B；带 `Accept-Encoding: gzip` 时压缩透传（14,842 B） |
| `GET /app/opencode-fnos/sw.js` | 200，32,399 B（上游真实 Service Worker，非旧 no-op） |
| `GET /app/opencode-fnos/api/info` | 200 JSON，版本 2.6.1 |
| `GET /app/opencode-fnos/openapi.json` | 200；175 条 API 路径（2.6.1 新增 `/api/pty` 等；见 §3.1） |
| 浏览器加载完整 UI（经网关） | 标题 OpenCode、会话界面正常渲染；Rune Wasm 启动（`window.__runeWasm`）；**无 console error / 无 CSP 错误 / 无失败资源请求**（仅有 headless 无 WebGPU 的正常 CPU 回退 warning） |
| 静态资源 | `boot.js`、`app.js`、`app_bg.wasm`（27.6MB）、`snippets/*`、字体、图标、manifest 均经网关成功加载 |
| 页面 URL | 保持 `http://127.0.0.1:8117/app/opencode-fnos/`（无尾斜杠页面资源解析正确） |


## 3.1 API / SSE / PTY WebSocket（经网关，2.6.1）

| 场景 | 结果 |
| --- | --- |
| `GET` 上游 `/openapi.json` 经网关 | 200；593,822 B；175 条路径（含 `/api/pty`、`/api/event` 等新 2.6 API） |
| `GET /api/event`（SSE） | 200；首帧 `data: {"id":"evt_…","type":"server.connected",...}`；3s 后客户端主动超时（连接保持，符合 SSE） |
| `POST /api/pty` 创建 PTY | 200；`pty_284aabb9…`，cwd 为私有 workspace/default-project，pid 正常 |
| `POST /api/pty/<id>/connect-token` | 200；返回一次性 ticket（60s） |
| WebSocket `/api/pty/<id>/connect?ticket=…` 经网关 | **WS OPEN**；收到 PTY 输出；发送 `echo PTY_OK_261\r` 后输出含 `PTY_OK_261`；网关正确转发升级与双向帧 |
| 中文文件 `/api/fs/read/%E6%80%BB%E7%BA%B2.md` | 200；内容 `第一章 总纲` |

> 注：以上测试使用隔离临时目录 + 显式 `GATEWAY_SOCKET`；PTY/WS 测试仅作用于临时上游实例。

## 4. 设置同步（2.6.1 新键）

| 场景 | 结果 |
| --- | --- |
| 在 `http://127.0.0.1:8117/app/opencode-fnos/` 页面写入 `opencode.global.dat:theme="dark"` | 约 2s 内上传 NAS（`ui-1000.json` 含 theme；`savedAt` 更新） |
| 换 `http://localhost:8117/app/opencode-fnos/` 打开（新 origin，localStorage 为空） | 引导脚本恢复快照：`window.__FNOS_UI_SYNC__.applied=true`；`data-scheme="dark"`（首帧即暗色）；localStorage 含 `opencode.global.dat:theme="dark"` |
| 在 localhost 清空 `localStorage` 后重载 | `applied=true`；theme 恢复；NAS 快照未被空值覆盖（空状态防护有效） |
| 引导脚本 | `window.__FNOS_UI_SYNC__` 存在，`meta` 含 `dirty/lastServerSavedAt`，`collect()` 只含白名单键 |
| 与上游 `boot.js` 兼容 | 注入脚本先于 module boot 执行；首帧主题由 `boot.js` 读取已恢复键应用；`needsSlash` 不触发（已重定向带斜杠） |

## 5. 2.5.1 旧设置迁移（`settings.v3`）

| 场景 | 结果 |
| --- | --- |
| NAS 快照仅含裸 `settings.v3`（`{"appearance":{"tabLayout":"vertical"}}`），UID 3000，新 origin `http://localhost:8117` | 加载后浏览器出现：裸 `settings.v3`、`opencode.global.dat:settings.v3`（上游迁移生成，内容相同）、`opencode.global.dat:layout` 等 |
| 同步回写 | NAS 快照合并为 3 键：`settings.v3`、`opencode.global.dat:settings.v3`、`opencode.global.dat:layout` |
| 页面运行 | 无 JS 错误；上游成功启动；`window.__FNOS_UI_SYNC__.applied=true` |

## 6. 同步范围/安全校验

| 项 | 结果 |
| --- | --- |
| PUT 含排除键（`server`、`prompt-history.v1`、`rune.launch.list`、`home.servers`、`opencode.settings:windowIds`、`opencode.window.browser.*:tabs`） | 这些键被网关丢弃，服务端快照只保留允许的 `settings.v3`、`opencode.global.dat:theme`、`opencode.global.dat:settings.v3` 3 键 |
| 跨站 Origin PUT | 403（同源校验） |
| 管理员头 | 页面/UI 资源/`__gateway/about` 无管理员头 = 403；`__gateway/health` 公开 200 仅返回状态 |
| 网关路径 | 拒绝 `..`/反斜杠/NUL；转发前按段 percent-encode；保留前缀约束 |
| 子进程环境 | `TRIM_*`/`wizard_*` 不传入 opencode（历史 v1.0.17 验证，2.6.1 代码沿用） |
| UI 注入边界 | 注入仅在 HTTP 响应中；磁盘/包内无 `server/ui`、无注入标记；`verify-fpk.sh` 验证无 `server/ui` |

## 7. 待真机确认（下一步）

- 用维护者 Root 私钥签名，并安装/升级到真机 fnOS；
- **重要**：在用户实际浏览器/手机浏览器验证 JSPI 兼容性；若不支持，需升级浏览器或改用支持的 PC 浏览器（上游要求 Chrome/Edge 137+、Firefox 153+、Safari 27+、iOS 27+）；
- 验证终端 PTY/WS、模型配置、会话、项目/授权目录、中文文件名（2.6.1 API 兼容）；
- 开发者中心上传签名包 → 解析 → 审核。


## 8. 2.0.0 真机问题与 2.0.1 修复（2026-12-18）

### 8.1 真机现象

- 真机升级到 2.0.0 后，从 fnOS 桌面打开：Rune UI 壳加载（窗口标题 Fncode for OpenCode），但页面显示 `无法连接到 OpenCode http://192.168.3.57:5666/app/opencode-fnos 没有响应。重试`（对应上游 i18n `rune.home.noServer.remoteTitle/remoteDescription`）。
- 同期网关/上游进程正常：gateway PID 687659、opencode 687677（2.6.1，端口 4096）；`gateway.log` 无 00:08 后 ERROR；应用中心 `APP_STARTED` 00:08:04。

### 8.2 根因复现

- 使用临时上游（2.6.1 二进制，端口 4399）下载 UI 资源：API 请求（`/api/info`、`/api/project`、`/api/session/active` 等）均由 Rune 前端以 **`credentials: "omit"`** 发起（浏览器网络记录 / JS 片段 `credentials:'omit'`）。
- 搭建“fnOS 模拟前置网关”：仅当请求带 `Cookie: fnos_session=1` 时向后端注入 `X-Trim-Isadmin: true` / `X-Trim-Userid: 1000`，否则返回 401；浏览器先设置 Cookie 再打开应用。
  - 修复前（2.0.0）：`/app/opencode-fnos/` 与脚本资源 Cookie=true，但 API/WebSocket 请求（如 `/api/session/active`）**cookie=false → 401**；UI 显示“无法连接到 OpenCode”。模拟日志中 49 个 cookie=false 请求。
  - 修复后（2.0.1）：适配脚本前置同源凭据 shim（包装 `window.fetch`，仅同源请求设 `credentials: "same-origin"`）；`window.__FNOS_UI_CREDENTIAL_SHIM__ === true`；`/api/info` 等 API 请求 `cookie=true` 且返回 200；UI 完整加载（Search sessions/New session/Choose model 等），无 401（仅浏览器内部 `manifest.webmanifest` 的 1 次 401 无害）；WebSocket `api/experimental/client-mcp` 升级 Cookie=true；设置同步与迁移仍正常。

### 8.3 修复前后本地对照

| 检查 | 2.0.0（模拟 fnOS 网关） | 2.0.1（模拟 fnOS 网关） |
| --- | --- | --- |
| 页面/脚本加载 | Cookie=true，UI 壳加载 | Cookie=true，UI 壳加载 |
| API `/api/info` 等 | cookie=false → 401，界面“无法连接” | cookie=true → 200，界面完整 |
| WebSocket | 无 Cookie 被网关拒绝（无法建立） | Cookie=true，升级成功 |
| `window.__FNOS_UI_CREDENTIAL_SHIM__` | 不存在 | `true` |
| 设置同步/旧键迁移 | 一直通过（直接网关注入头测试） | 通过 |

### 8.4 实机验证状态

- 2.0.0 已在真机安装并复现该问题；
- 2.0.1 已完成本地模拟 fnOS Cookie 门控网关验证，**尚待维护者签名后在真实 fnOS 应用中心安装/升级复验**。


## 9. 2.0.1 真机问题：设置跨地址不同步与 2.0.2 修复（2026-12-18 中午）

### 9.1 真机现象

- 设备：fnOS 真机；版本 2.0.1（00:37 安装），网关/上游运行正常，UI 可打开；
- 在 IPv6 直连地址 `http://[2409:...]:5666/app/opencode-fnos` 的「偏好设置」中修改“自动接受权限”“显示智能体”等，同地址刷新保留；
- 打开 HTTPS FN Connect 地址（`https://csxzzorx.fnos.net/...`）时，两个开关为另一套值；两地址互不同步；
- 安装侧网关日志无 `ui settings saved`，`/vol1/@appdata/opencode-fnos/settings` 不存在 —— 说明设置从未成功写入 NAS 快照。

### 9.2 根因

- 2.6.1 Rune UI 把偏好写入 `opencode.global.dat:settings.v3`、`opencode.global.dat:rune.settings`（本地浏览器测试已确认；切换「自动接受权限」会使 `settings.v3` 出现 `permissions.autoApprove:true`，切换「显示智能体」会改变 `general.showCustomAgents`）；
- 引导脚本检测变化后请求 `PUT /__gateway/ui-settings`；2.0.1 网关的 `isSameOriginRequest` 要求 `new URL(Origin).host === req.headers.host`；
- fnOS 的 nginx 配置（`/usr/trim/nginx/conf/conf.d/trim_http_cgi.conf` 的 `location /app/`）设置 `proxy_set_header Host $host`，**Host 不带端口**；`trim_http_cgi` 还可能进一步改写 Host；IPv6 直连的 Origin 含 `:5666`，于是 Origin.host !== Host → 所有保存请求被误判为跨站并返回 403；
- 结果：浏览器本地 localStorage 各自保存（同地址可持久化），NAS 无快照，不同地址“各管各的”。2.0.1 的 `dirty=true` 标记还可能在多个地址间遗留，造成旧设置回写。

### 9.3 2.0.2 修复与验证

- 修复：`isSameOriginRequest` 接受 `Sec-Fetch-Site: same-origin`、注入脚本的 `X-Fnos-Adapter: ui-sync/ui-restart` 头（跨源需 CORS 预检而网关不授权），或 Origin 与 Referer 同源且 Referer 在应用前缀下；跨站/同站异源仍 403 并记录 WARN；快照 meta 记录 `dirtyAt`，NAS 较新快照覆盖旧 dirty；`pagehide` 改用带自定义头的 fetch keepalive；客户端保存失败输出 console warning。
- 模拟环境：前端网关仅当 Cookie 存在才注入 `X-Trim-*`，并把 Host 端口**去掉**（模拟 nginx `Host $host`）；后端为 2.0.2 网关 + 2.6.1 上游；Chromium 160：
  - 修复前式请求（无适配器头、Host 去端口、Origin 带端口）→ **403**；2.0.2 脚本保存请求带 `X-Fnos-Adapter` → **200**，日志 `ui settings saved`，生成 `PKGVAR/settings/ui-1000.json`（2310 B，含 `settings.v3`/`rune.settings`/`layout`）；
  - A 地址 `http://127.0.0.1:8130/app/opencode-fnos` 切换「自动接受权限」=开、「显示智能体」=关 → 快照 `settings.v3` 中 `permissions.autoApprove=true`、`general.showCustomAgents=false`；B 地址 `http://localhost:8130/app/opencode-fnos` 打开 → `window.__FNOS_UI_SYNC__.applied=true`、`lastServerSavedAt` 同快照、两开关显示 开/关，`settings.v3`/`rune.settings` 一致；
  - 预置旧版遗留 `fnos.ui-sync.meta={dirty:true,dirtyAt:0}` + 旧 `settings.v3`（`autoApprove:false`），在有较新 NAS 快照的新 origin 打开 → `applied=true`，采用快照（自动接受=开）；
  - 安全：伪造 `Origin: http://evil.example` + `Sec-Fetch-Site: cross-site` → 403；同站异源（不同端口）→ 403；无 Origin 的 CLI 管理员 PUT → 200；带 `X-Fnos-Adapter` 且 Host 去端口 → 200；带应用前缀 Referer 且 Host 去端口 → 200；
  - 回归：`verify-fpk.sh` 通过（`FNOS_UI_CREDENTIAL_SHIM`、`x-fnos-adapter`）；`dev-check`/`verify-upstream-integrity` 通过。

### 9.4 真机验证状态

- 2.0.1 已在真机安装并复现“设置跨地址不同步”；
- 2.0.2 已完成本地模拟 fnOS 网关（Cookie 门控 + Host 去端口 + 双 origin + dirtyAt）验证；真机 2.0.2 已于 13:17–13:19 出现 `ui settings saved`（见 §10.1），设置写入 NAS 成功。升级后需先在要保留设置的地址打开 2–3 秒，再打开其他地址。


## 10. 2.0.2 真机确认与 2.0.3：会话媒体 `session_asset`（2026-12-18 下午）

### 10.1 2.0.2 设置同步真机确认

- 用户升级 2.0.2 后，gateway.log 于 13:17–13:19 多次出现：
  `[INFO] ui settings saved {"uid":"1000","keys":8,"incoming":8,"bytes":7695,"savedAt":1797571053436}` 等；
- 说明设置已写入 NAS 快照（2.0.1 时该日志从未出现、`settings/` 不存在）；2.0.2 的 Host 改写同源校验修复在真机生效。首个地址迁移流程仍为“先原地址打开 2–3 秒再换地址”。

### 10.2 2.0.2 真机问题：Media 面板报 `session_asset`

- 截图：会话右侧 Media 面板显示“Couldn't load session media. Check the connection and the server's session_asset setting.”（中文对应提示）；
- 检查 installed 2.0.2 进程正常；gateway.log 无崩溃/错误；
- 本地启动 2.6.1 上游（临时目录）：默认配置下创建会话后
  `GET /api/experimental/session/<id>/asset` → **503**
  `{"_tag":"ServiceUnavailableError","message":"Session assets are off. Turn on the session_asset flag.","service":"session_asset"}`；
- 上游 OpenAPI 说明该接口 “Behind the session_asset flag; 503 while it is off”；`session_asset` 是上游 2.6.1 的实验性开关，release 默认关闭；我们的 `OPENCODE_CONFIG_CONTENT` 之前仅含 `update:"disable"`。

### 10.3 2.0.3 修复与验证

- 网关默认配置改为 `OPENCODE_CONFIG_CONTENT={"update":"disable","experimental":{"session_asset":true}}`（上游支持配置项，不改代码/文件）；
- 本地直接上游验证：同样配置下 `/api/experimental/session/<id>/asset` → **200** `{"data":[],"cursor":{},"counts":null}`；
- 网关验证（2.0.3 gateway + 2.6.1 上游，隔离目录）：子进程环境 `OPENCODE_CONFIG_CONTENT` 含 `experimental.session_asset:true`；经 `/app/opencode-fnos` 创建会话后 `GET .../asset` → **200**；根页面 → **200**；
- 回归：`dev-check`、`verify-upstream-integrity`、`build-fpk`、`verify-fpk` 通过（特性检查新增 `session_asset`）；2.0.2 设置同步逻辑无改动；
- 待真机：2.0.3 安装后实际打开含媒体的会话确认 Media 面板渲染；若时间线需直接展示媒体，另需设置 → 实验 → 时间线中的媒体（客户端实验显示项）。

### 10.4 结论

- 2.0.3 解决上游 `session_asset` 默认关闭导致的会话媒体 503；未修改上游文件，仅通过官方配置开启；
- 2.0.2 设置跨地址同步已真机确认；2.0.3 保留全部既有修复。
