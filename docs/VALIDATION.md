# 验证记录（v2.6.7-2 设置同步修复 / OpenCode 2.6.7，2026-12-26）

> 环境：fnOS 1.2.1202 x86（构建/测试）；Node 24；OpenCode 官方 2.6.7 二进制（x86 + arm64）；本地联调使用隔离临时目录（`env -i` + 显式临时 `GATEWAY_SOCKET`）。§3–§10 为 2.0.x/OpenCode 2.6.1 阶段的历史记录；§11 为 2.1.0/2.6.3；§12 为 2.2.0/2.6.5 过渡构建；§13 为 2.6.5；§14 为 2.6.5-1；§15 为 2.6.6；§16 为 2.6.6-1 诊断构建；§17 为 2.6.6-2 修复构建；§18 为 v2.6.7，§19 为 v2.6.7-1，**当前 v2.6.7-2 见 §20**；§1 为当前上游基线，§2 为 2.6.7 的门禁记录。
> 浏览器：Chromium 1255（Chrome for Testing 159），headless；经网关 `/app/opencode-fnos/` 访问。注：2.6.4+ 上游已改用标准 async WebAssembly、不再要求 JSPI；当前文档中 2.6.1 历史的 JSPI 说明仅用于当时验证。

## 1. 上游基线与官方校验（2.6.7，x86 + arm64）

| 项 | 结果 |
| --- | --- |
| 官方 Release | `v2.6.7`（2026-12-22T10:06:34Z）；资产含 `opencode-linux-x64.tar.gz`、`opencode-linux-arm64.tar.gz`、`SHA256SUMS` |
| x86 归档 | 129,773,307 B；SHA256 `528ca8f31e1260ac12e3a1898227637fec5254fd0286f0b56dbe740b8ba87217`（与官方 GitHub 资产 digest 一致） |
| x86 二进制 | 271,288,496 B；SHA256 `e92f7128630d206bd32ae5a8e9adfed106b1c97082ffdc591e742ae6a396d34f`；`--version` = `opencode v2.6.7` |
| arm64 归档 | 127,608,651 B；SHA256 `0dfa90d9c80b232d017b6d14432306e47ed491eb9e99efdf2a8c2b4e261ee184`（与官方 GitHub 资产 digest 一致） |
| arm64 二进制 | 264,752,120 B；SHA256 `1eeba81d810fff55f6cfbbacbeb566ee8b39c542b21650137000879294643634`；ELF 64-bit LSB executable, ARM aarch64；x86 主机未执行（哈希 + ELF AArch64 校验） |
| 缓存来源 | `.cache/opencode-linux-x64.tar.gz`、`.cache/opencode-linux-arm64.tar.gz`；`fetch-upstream.sh 2.6.7 all` 校验并写入 `app/server/opencode`、`opencode-arm` |
| 上游行为变化 | 2.6.7：启动与前端包加载性能优化、更小的 Web/Desktop 包体、插件与远程 GUI 修复、终端/IME/Kitty 键盘协议修复，以及上游 UI 引擎修复；2.6.4 起的标准 async WebAssembly（Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI）与同源反代会话过期修复继续保留；2.6.3 的原生同源凭据、Rune 崩溃修复保留 |

> 2.6.1/2.6.3/2.6.5 历史基线见 §11–§14；2.6.6 及 2.6.6-1/-2 见 §15–§17；当前以 2.6.7 为准。

## 2. 构建/打包门禁（v2.6.7）

| 项 | 结果 |
| --- | --- |
| `scripts/dev-check.sh` | shell 语法、JSON、manifest、i18n 占位符、文档链接全部 OK；并校验 `version` = 上游 2.6.7、开发者/发布者链接 |
| `scripts/verify-upstream-integrity.sh` | x86（`e92f7128…`，v2.6.7 执行校验）与 arm（`1eeba81d…`，ELF AArch64 交叉校验）通过 |
| `scripts/fetch-upstream.sh 2.6.7 all` | 使用 `.cache` 官方归档；归档+二进制 SHA256 校验通过；写入 `BASELINE=2.6.7` |
| `scripts/stage-app.sh` | x86/arm staging 成功：manifest `platform=x86`/`arm`；`UPSTREAM-INFO.json` 含 arch/platform/归档哈希/二进制哈希/fpkVersion |
| `scripts/build-fpk.sh --arch all` | 成功；两包均无 `server/ui`、无 UI 构建步骤 |
| `scripts/verify-fpk.sh`（两个 unsigned 包） | 成员/体积/`platform`/无 `server/ui`/对应架构二进制哈希/`UPSTREAM-INFO.json`/网关特性全部通过 |
| x86 unsigned | `dist/opencode-fnos-x86-v2.6.7-oc-2.6.7-unsigned.fpk`，**132,056,083 B**，SHA256 `a2b765c199ad556744edb92632b0eef21edfe107f44636afd77c14fa557f615b` |
| arm unsigned | `dist/opencode-fnos-arm-v2.6.7-oc-2.6.7-unsigned.fpk`，**131,231,778 B**，SHA256 `303be4493e050ec70aab6019f8e3a0d0231fdcd4cd7ec3769473a567779f71b3` |
| 签名包 | **2.6.7 signed 已由维护者签发**（x86 132,056,939 B `a89c4ee1…`、arm 131,234,113 B `f5c57dda…`；均通过 `verify-fpk --require-signature`）；历史 2.6.5/2.6.6 signed 保留在 `sign-build/`（不入 git） |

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

## 7. 待真机确认（2.6.1 历史记录）

- 用维护者 Root 私钥签名，并安装/升级到真机 fnOS；
- **重要**（当时）：在用户实际浏览器/手机浏览器验证 JSPI 兼容性；若不支持，需升级浏览器或改用支持的 PC 浏览器（当时上游要求 Chrome/Edge 137+、Firefox 153+、Safari 27+、iOS 27+；2.6.4 起已不再要求 JSPI）；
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


## 11. v2.1.0：OpenCode 2.6.3 + x86/ARM64 + Web UI panic 修复（2026-12-18 傍晚）

### 11.1 真机问题（2.0.3 / OpenCode 2.6.1）

- 16:59 在 FN Connect HTTPS 打开的会话页出现：
  “OpenCode ran into a problem / Reload this tab to continue.”，错误文本 **`range end index 317 out of range for slice of length 316`**；
- 进程与网关无错误日志；UI 由 Rune（Rust/Wasm）渲染，该错误为 UI 错误边界捕获的 **Rust panic（越界切片）**，非网络/数据问题；
- 上游同类 issue #72121（`range start index 1381 out of range for slice of length 1372`，创建子代理时 Firefox WebUI 崩溃），由 PR #72160（Rune pin → `4c14c01bdb`，`fix(rune-runtime): isolate PaintKeep and CyclePaint across isolated paint walks`）修复；OpenCode 2.6.3 发布说明列出 “Web UI auth and crash fixes”（#72160、#72165 Wasm 预热保护、#72181 原生同源凭据）；Rune 运行时崩溃修复与启动预热保护均在 2.6.3 中；
- 我们无法在本机复现用户具体会话/浏览器触发条件（无法访问用户浏览器会话）；按上游修复升级 2.6.3。若升级后仍出现，需用户提供 console 日志/复现步骤。

### 11.2 2.6.3 适配验证（本地）

- 已验证 2.6.3 默认 `session_asset` 仍为关闭：临时目录启动 `opencode serve`（默认配置）→ `GET /api/experimental/session/<id>/asset` → **503**；配置 `experimental.session_asset:true` 后 → **200**；
- 2.1.0 网关 + 2.6.3 x86（隔离临时目录、`env -i`）+ 模拟 fnOS 网关（仅带 `fnos_session=1` Cookie 时注入 `X-Trim-*`；Host 去端口；8150→8151）：Chromium 160 打开 `http://127.0.0.1:8150/app/opencode-fnos/`：
  - 新 UI（Home）加载；**99 个请求全部 `cookie=true`**、0 失败、0 console 异常；`window.__FNOS_UI_CREDENTIAL_SHIM__` = undefined（shim 已移除）；API `/api/info`、`/api/session/active` 200；
  - 经模拟网关/网关的 `GET /api/experimental/session/<id>/asset` → **200**；
- 设置跨地址同步（2.6.3，无 shim）：两个 origin（`127.0.0.1:8150` / `localhost:8150`）：
  - A 切换「Show agent」等 → `ui settings saved`（3 键/2311 B），`PUT /__gateway/ui-settings` 200；
  - B 打开 → `__FNOS_UI_SYNC__.applied=true`；`settings.v3`（2163 字符）与 `rune.settings` 在 A/B 完全一致；gateway 无错误；
  - 注：2.6.3 的 Home/设置页渲染较 2.6.1 慢，CDP 读取 `switches` 时 B 页面尚未完成设置面板渲染，但 localStorage 数据已一致；不影响同步结论；
- 构建/校验：`fetch-upstream.sh 2.6.3 all`、`stage-app.sh`（x86/arm）、`build-fpk.sh --arch all`、`verify-fpk.sh` 两个包均通过；详见 §2；
- ARM64：归档/二进制哈希与官方一致，ELF AArch64 校验通过，arm FPK 结构/元数据/体积（129,916,388 B）通过；**未在 ARM 真机运行**。

### 11.3 结论

- 2.1.0 补齐 OpenCode 2.6.3 同步、原生同源凭据（移除 shim）、x86/ARM64 双架构，并以 2.6.3 上游 Rune 崩溃修复应对真机 panic；需升级真机/ARM 真机复验后关闭问题。

## 12. v2.2.0：OpenCode 2.6.5 同步与浏览器兼容扩展（2026-12-20，过渡构建）

### 12.1 上游基线与变化

- 官方归档/二进制（见 §1）：x86 归档 `cf5c9430…` / 二进制 `e28957f7…`（v2.6.5）；arm64 归档 `4e0eff93…` / 二进制 `c8781f96…`；`.cache` 归档与官方 `SHA256SUMS` 一致；
- 上游 2.6.4 关键变化：Web UI 改用 standard async WebAssembly，最低 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI；同源反向代理/SSO 会话过期修复（顶层导航 network-first + 循环保护重载）；Web 粘贴不依赖 `clipboard-read`；Rune IME/焦点改进；
- 上游 2.6.5：快捷键（Settings › Shortcuts › Prompt）、项目侧栏操作、全宽文件预览、Gemini Helium 默认等；保留 2.6.3 的原生同源凭据与 Rune 崩溃修复；`session_asset` 在 2.6.5 仍默认关闭。

### 12.2 本地验证（2.6.5 + 2.2.0 网关）

- 默认上游（不启用 `session_asset`）：`GET /api/experimental/session/<id>/asset` → **503**（与 2.6.3 一致）；2.2.0 网关配置（启用该开关）经模拟网关 → **200**；
- 模拟 fnOS 网关（Cookie 门控 + Host 去端口；Chromium 160；2.6.5 x86）：
  - UI（Home）加载，`?settings=` 设置页正常；`__FNOS_UI_CREDENTIAL_SHIM__` = undefined；
  - **237 个请求全部 `cookie=true`、0 失败、0 console 异常**；
  - 设置同步：A 切换「自动接受权限」「显示智能体」→ `ui settings saved`（3 键/2324 B）、PUT 200；B 打开 `applied=true`，两开关一致；A/B 的 `settings.v3`/`rune.settings` 完全相同（2164 字符）；
  - 会话资产 API 200；
- 构建/校验：`fetch-upstream.sh`、`stage-app.sh`、`build-fpk.sh --arch all`、`verify-fpk.sh` 全部通过（§2）；
- ARM64：双架构包结构、哈希、ELF 校验通过；未在 ARM 真机运行；
- 浏览器兼容：2.6.4 上游最低版本已确认写入文档；本机仅有 Chromium 160，未实测旧版 Chrome/Firefox/Safari；需真机/多浏览器复验。

### 12.3 结论

2.2.0 同步 2.6.5，适配层无需新功能改动（继续原生同源凭据、设置同步注入、`X-Fnos-Adapter` 校验、`session_asset` 启用）；浏览器要求放宽和同源反代会话过期修复属于上游收益。继续一包一版（2026-12-20 决策）；待真机 x86/ARM 与多浏览器复验后发布。


## 13. v2.6.5：应用版本与上游同步、开发者/发布者链接、重建包（2026-12-20，历史）

### 13.1 变更

- `apps/opencode-fnos/manifest`：`version = 2.6.5`（= 上游 2.6.5）；`maintainer = anomalyco/opencode`、`maintainer_url = https://github.com/anomalyco/opencode`；`distributor = lujih/fnos-opencode`、`distributor_url = https://github.com/lujih/fnos-opencode`；
- `scripts/dev-check.sh` 新增：应用版本必须等于 `docs/upstream-baseline.json` 的 `upstream`，且开发者/发布者 URL 指向指定仓库；
- `scripts/verify-fpk.sh` 新增：manifest `version` 必须等于上游基线、`maintainer_url`/`distributor_url` 必须为上述值；
- `README`/`STORE-SUBMISSION`/`STATUS`/`NEXT`/`RELEASING`/`DEVELOPMENT`/`UPSTREAM-INTEGRITY`/`NOTICE` 同步版本策略与链接；2.2.0 为同一上游 2.6.5 的过渡构建，由 2.6.5 替代；
- 使用 2.6.5 版本号重建 x86/arm unsigned 包（含更新后的 manifest/NOTICE）；适配层运行时代码无改动。

### 13.2 验证

- `./scripts/dev-check.sh`：`OK version matches upstream (2.6.5) and developer/publisher links`，全部门禁通过；
- `./scripts/verify-fpk.sh`（两个新包）：通过（含 version=upstream 与开发者/发布者链接断言）；
- 包大小/SHA256：x86 **132,177,522 B** / `6323fe5dc4efdba1344a42e36f30f9894c9b68aae5a7bacdba9eb61d7baec901`；arm **131,333,068 B** / `7d7ecc4f8b58156481cd064d8e9a9160e8e2b6e294603964e078c793745fd86a`；
- OpenCode 2.6.5 功能验证沿用 §12（2.6.5 + 模拟 fnOS 网关 + Chromium 160：237 请求全部带 Cookie；双 origin 设置同步一致；会话资产 200；默认配置仍 503）；本次仅版本/元数据变化；
- 未完成：真实私钥签名、真机 x86 2.6.5 升级、ARM 真机运行、真实多浏览器兼容。

### 13.3 结论

2.6.5 完成应用版本号与上游同步、开发者/发布者链接更新与重建；构建、元数据与既有功能验证通过；等待维护者签名与真机复验。仅适配层修复而上游版本未变时，需另议三段式版本号方案（当时无法复用 2.6.5）。

## 14. v2.6.5-1：适配层安全/生命周期修复与重建（2026-12-21，历史）

### 14.1 范围

基于 2.6.5（上游 OpenCode 2.6.5）的适配层修复：网关同源/CSRF 与 WebSocket、并发重启、PID/启动清理、卸载数据、路径/头/日志、许可证入包、集成测试。上游二进制未改。

### 14.2 修复摘要

- 代理写请求与 WS 升级执行同源校验；Referer 只与可信 Host 比较；WS 兼容 fnOS 去端口 Host 且无 Referer 的场景；校验后才改写 Origin。
- 并发 restart 互斥；exit handler 只处理当前子进程；`cmd/main` 通过 `/proc/<pid>/cmdline` 校验 PID，已有 socket 且 PID 无效时拒绝启动第二实例；启动就绪失败先 stop。
- `stop`/`status` 不再依赖 curl/Node/密码文件；端口上限 65535；未知命令写 `TRIM_TEMP_LOGFILE`。
- 卸载 remove 删除 `settings/`、pid、`settings.env`、tmp；配置文案统一；密码为空/权限错误时失败。
- `upgrade_init` 先 `umask 077` 并立即建 0700 备份；`upgrade_callback` 先 `set -u`、先设 PATH 再 git 初始化。
- 前缀按段匹配；`..` 按段判断；重复 `X-Trim-*` 拒绝；剥离 NAS Cookie、`X-Trim-*`、客户端伪造的 `Forwarded`/`X-Forwarded-*`/`X-Real-IP`；proto 仅 http/https。
- 运行期日志 5MB 轮转；stderr 独立文件；WS TCP keepalive；监听失败正确退出；设置快照按 uid 串行化；HTML 5MB 上限；上游响应头 30s 超时。
- FPK 内加入 `licenses/Apache-2.0.txt`、`licenses/OpenCode-MIT.txt`；`verify-fpk --require-signature`。

### 14.3 验证

| 项 | 结果 |
| --- | --- |
| 网关集成测试 | `node --test tests/gateway/*.test.mjs`：**13/13 通过**（管理员门槛、HTML 注入、前缀边界、路径穿越、重复头、Cookie/转发头清洗、跨站 POST/WS 拒绝、同源 WS、去端口 Host WS、设置快照 0600/0700、并发设置合并、并发重启） |
| 真实 UI（2.6.5 + 2.6.5-1 网关） | 模拟 fnOS 网关（Cookie 门控 + Host 去端口）+ Chromium 1255（Chrome 159）：**447 个请求全部带 Cookie、0 失败、0 console 异常**；双 origin 设置同步一致（`settings.v3` 2164 字符，两个开关一致）；会话资产接口 200 |
| 上游默认配置 | `session_asset` 仍默认关闭（`/api/experimental/session/<id>/asset` → 503）；2.6.5-1 启动配置启用后 → 200 |
| x86 unsigned | `dist/opencode-fnos-x86-v2.6.5-1-oc-2.6.5-unsigned.fpk`，**132,179,100 B**，SHA256 `053c02cacb15d84563d298e089ba5c3113425b6ab6498b1058d2208a3f98f380`；`verify-fpk` 通过 |
| arm unsigned | `dist/opencode-fnos-arm-v2.6.5-1-oc-2.6.5-unsigned.fpk`，**131,337,282 B**，SHA256 `6a4b6397a1e5ce1c500810dd038c03ad13ef33cd0e4a46d6f0ddd5fe7e3052b4`；`verify-fpk` 通过 |
| 上游一致性 | 两个架构二进制 SHA256 与 2.6.5 基线一致；`verify-upstream-integrity` x86/arm 通过 |

### 14.4 未完成 / 限制

- **ARM 真机**：无 ARM 设备，arm 包只做哈希、ELF AArch64、FPK 校验；不得据此提交 ARM 商店包。
- **真机 x86 2.6.5-1**：尚未安装复验（当时真机为 2.6.5）。
- **2.6.5-1 签名**：尚未用真实私钥签发；Release 只提供 unsigned 测试包。
- **多浏览器**：只在 Chromium 1255 上验证；Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+ 的最低版本来自上游说明，未逐一实测。

## 16. v2.6.6-1：诊断构建（2026-12-22，当前诊断版）

### 16.1 范围

基于 2.6.6（OpenCode 2.6.6）的诊断构建，不修改上游二进制；用于定位终端创建/消息发送 POST 被 403 的问题。`cmd/main` 设置 `OPENCODE_FNOS_DIAG=1`，网关将脱敏请求事实写入 `/tmp/opencode-fnos-request-diag.log`（0644、2 MB 轮转）。

记录字段：时间、method、path（不含 query）、Host、Origin、Sec-Fetch-Site、Cookie 是否存在、X-Trim-Isadmin/Userid 是否存在、响应状态、拒绝原因（`admin-only` / `cross-origin`）、耗时。**不记录任何头部值、Cookie 或 token。**

### 16.2 验证

| 项 | 结果 |
| --- | --- |
| 静态检查 | `dev-check.sh` 通过；`node --check gateway-proxy.mjs`、`bash -n cmd/main` 通过 |
| 网关集成测试 | 13/13 通过 |
| 正常 POST | `/api/session` → **200**，日志 `status=200`、`reason=""`、`trimAdmin=yes`、`trimUser=yes` |
| 缺管理员头 | `/api/session` → **403**，日志 `reason=admin-only`、`trimAdmin=no`、`trimUser=yes` |
| Host 去端口 + Origin 带端口 + 无 Sec-Fetch-Site | `/api/session` → **403**，日志 `reason=cross-origin`、`host=127.0.0.1`、`site=""` |
| 日志脱敏/权限 | 0644；仅记录存在性布尔值与 Host/Origin/Site，无头部值 |
| x86 unsigned | `dist/opencode-fnos-x86-v2.6.6-1-oc-2.6.6-unsigned.fpk`，**132,614,826 B**，SHA256 `a6201a0a5a608ba22559d46ad53c249223cb671dc812127b9f2a5212ef3f994b`；`verify-fpk` 通过 |
| arm unsigned | `dist/opencode-fnos-arm-v2.6.6-1-oc-2.6.6-unsigned.fpk`，**131,785,366 B**，SHA256 `0f724a2fa26adc1addb0ceb620ad2d4bcf035fd9c101c163d71486e947fa8748`；`verify-fpk` 通过 |

### 16.3 未完成 / 限制

- **待真机复现**：需安装 2.6.6-1，打开终端/发送消息各一次，让日志记录失败请求；随后由维护者读取 `/tmp/opencode-fnos-request-diag.log` 判断是 `admin-only`、`cross-origin` 还是 fnOS 登录重定向。
- 本版**不含根因修复**；确认日志后再发正式修复版。
- ARM 仍仅交叉校验，无 ARM 真机。

## 17. v2.6.6-2：修复 fnOS 统一网关下 POST 误判跨站（2026-12-22，当前）

### 17.1 根因

2.6.6-1 真机诊断日志显示：所有失败 POST（terminal、session prompt、client-mcp token、goal/get 等）均为 `host=192.168.3.57`（无端口）、`origin=http://192.168.3.57:5666`、`site=""`（Sec-Fetch-Site 被网关剥离）、`cookie=yes`、`trimAdmin=yes`、`trimUser=yes`、`status=403`、`reason=cross-origin`；同一页面的 GET 请求均为 200。旧 `isSameOriginRequest()` 在 Host 无端口时直接返回 false，导致所有带 Origin 的 POST 被误判。

### 17.2 修复

- `isSameOriginRequest()`：Host 无端口时，若 Origin 主机名与 Host 一致则放行；显式 `Sec-Fetch-Site: cross-site` 仍拒绝；Host 带端口时仍要求 Origin 端口完全一致。
- 保留 opt-in 诊断日志（`OPENCODE_FNOS_DIAG=1`），正式包默认关闭。
- 新增集成测试覆盖 port-less Host + 匹配 Origin + 无 Sec-Fetch-Site（放行）与显式 cross-site（拒绝）。

### 17.3 验证

| 项 | 结果 |
| --- | --- |
| 网关集成测试 | **14/14 通过**（新增 port-less Host 用例） |
| port-less Host + 匹配 Origin + 无 Sec-Fetch-Site | **200** |
| port-less Host + `Origin: https://evil.example` + `Sec-Fetch-Site: cross-site` | **403** |
| 真机 | 待安装 2.6.6-2 后复验终端/消息发送 |
| x86 unsigned | `dist/opencode-fnos-x86-v2.6.6-2-oc-2.6.6-unsigned.fpk`，**132,615,788 B**，SHA256 `2944bb5f089155ab0abaee9ad2d966dbe3fac8f682fc9a09bdadcb4785463077`；`verify-fpk` 通过 |
| arm unsigned | `dist/opencode-fnos-arm-v2.6.6-2-oc-2.6.6-unsigned.fpk`，**131,784,922 B**，SHA256 `397c051409faed9292e3295302b464b491f272ee976b754f9007892993b35a3b`；`verify-fpk` 通过 |

### 17.4 未完成 / 限制

- **2.6.6-2 真机复验**：需安装后重试终端与消息发送；若仍失败，可用 `OPENCODE_FNOS_DIAG=1` 重新开启日志。
- **ARM 真机/签名/商店提交**仍未完成。
- **签名密码学校验**：fnpack 无 verify 子命令，仅校验包内 `META-INF` 结构与证书一致性。

## 15. v2.6.6：同步 OpenCode 2.6.6（2026-12-21，当前）

### 15.1 范围

纯上游同步（OpenCode 2.6.5 → 2.6.6）：应用/FPK 版本为 `2.6.6`；适配层无功能改动，2.6.5-1 的网关与生命周期加固全部保留。

### 15.2 上游基线

见 §1。两份归档的大小与 SHA256 与官方 GitHub v2.6.6 资产 digest 一致；x86 二进制 `--version` = `opencode v2.6.6`；arm64 为 ELF AArch64（x86 主机未执行）。

### 15.3 验证

| 项 | 结果 |
| --- | --- |
| 网关集成测试 | `node --test tests/gateway/*.test.mjs`：**13/13 通过** |
| 隔离网关 + 2.6.6 x86 | `/api/info` 返回 `version=2.6.6`；会话资产接口经网关 **200**；设置 PUT 200 且 `PKGVAR/settings/ui-1000.json` 权限 **0600**；伪造跨站 Origin **403**；`/__gateway/diagnostics` 正常 |
| Chromium 1255 + CDP 双 origin | A（`127.0.0.1`）79 个请求、B（`localhost`）72 个请求；无 4xx/5xx、**0 console 错误**；B 仅 1 个主动中止的 `fetch`（`ERR_ABORTED`）；Service Worker 安装并 `activated`；B 打开时 `applied=true`，自定义同步键与 `settings.v3` 均从 NAS 快照恢复 |
| x86 unsigned | `dist/opencode-fnos-x86-v2.6.6-oc-2.6.6-unsigned.fpk`，**132,616,938 B**，SHA256 `547cc451e7b6f23f2ab9b1417492a1eb2d02aa8fd7104a2d492f2a87d7df01a2`；`verify-fpk` 通过 |
| arm unsigned | `dist/opencode-fnos-arm-v2.6.6-oc-2.6.6-unsigned.fpk`，**131,783,677 B**，SHA256 `01106ae2a8d8b772d01dc4ff72c7e19497caac6c180b89791f635805c70f8270`；`verify-fpk` 通过 |
| 上游一致性 | 两个架构二进制 SHA256 与 2.6.6 基线一致；`verify-upstream-integrity` x86/arm 通过 |

> UI 测试网关使用 `GATEWAY_DEV_BYPASS_ADMIN=1`：CDP 的 `Network.setExtraHTTPHeaders` 不作用于 Service Worker 脚本请求，而真实 fnOS 前置网关会为所有请求注入 `X-Trim-*` 身份头。浏览器仍以 `127.0.0.1` / `localhost` 双 origin 访问同一网关。

### 15.4 未完成 / 限制

- **ARM 真机**：无 ARM 设备，arm 包只做哈希、ELF AArch64、FPK 校验；不得据此提交 ARM 商店包。
- **真机 x86 2.6.6**：已安装（2026-12-22 00:12），但尚未完成功能复验；2.6.6-1 诊断包未安装。
- **2.6.6 签名与发布**：尚未用真实私钥签发，GitHub Release 尚未发布 `v2.6.6`。
- **多浏览器**：只在 Chromium 1255 上验证；Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+ 的最低版本来自上游说明，未逐一实测。

## 18. v2.6.7：同步 OpenCode 2.6.7（2026-12-23）

### 18.1 范围

纯上游同步（OpenCode 2.6.6 → 2.6.7）：应用/FPK 版本为 `2.6.7`；适配层无功能改动，2.6.6-2 的网关 POST 同源判定修复与 2.6.5-1 的网关/生命周期加固全部保留。

### 18.2 上游基线

见 §1。两份归档的大小与 SHA256 与官方 GitHub v2.6.7 资产 digest 一致；x86 二进制 `--version` = `opencode v2.6.7`；arm64 为 ELF AArch64（x86 主机未执行）。

### 18.3 验证

| 项 | 结果 |
| --- | --- |
| 网关集成测试 | `node --test tests/gateway/*.test.mjs`：**14/14 通过** |
| 隔离网关 + 2.6.7 x86 | `/__gateway/health` 返回 `{"gateway":"ok","upstream":"running"}`；页面与 UI 资源经网关加载成功；设置同步 PUT 成功，`PKGVAR/settings/ui-1000.json` 权限 **0600**；网关日志无 403/拒绝记录（显式跨站 Origin 拒绝由集成测试覆盖） |
| Chromium 1255 + CDP 双 origin | A（`127.0.0.1`）64 个应用请求、B（`localhost`）56 个应用请求；无 4xx/5xx、**0 console 错误**；A 仅 1 个主动中止的 `fetch`（`ERR_ABORTED`）；Service Worker 安装并 `activated`，控制两个客户端；B 打开时 `applied=true`，自定义同步键与 `settings.v3` 均从 NAS 快照恢复 |
| x86 unsigned | `dist/opencode-fnos-x86-v2.6.7-oc-2.6.7-unsigned.fpk`，**132,056,544 B**，SHA256 `fd873ff5405716949a94838e72a83356751d942e8f0174509c83d7d22a11ff5b`；`verify-fpk` 通过（含源码一致性比对） |
| arm unsigned | `dist/opencode-fnos-arm-v2.6.7-oc-2.6.7-unsigned.fpk`，**131,230,691 B**，SHA256 `9d32aa10102a52e33533058ffedc5a6a7776df769bc8fe9dea302afa457e9604`；`verify-fpk` 通过（含源码一致性比对） |
| B0 清理门禁 | `tests/scripts/clean.test.sh`：**13/13 通过**（默认保留全部 signed、旧 unsigned 清理、缺 version / baseline 不一致时失败且不删除、`--prune-signed --yes` 仅归档旧包、SHA256SUMS 自检） |
| B0 篡改门禁 | `verify-fpk --require-signature`：未篡改 signed 包通过（checksums 22/22、manifest md5 匹配、证书匹配）；篡改 `cmd/config_init`、夹带未覆盖成员、篡改 `app.tgz` 内 `server/gateway-proxy.mjs` 的包**全部被拒绝（rc=1）** |
| 上游一致性 | 两个架构二进制 SHA256 与 2.6.7 基线一致；`verify-upstream-integrity` x86/arm 通过 |

> UI 测试网关使用 `GATEWAY_DEV_BYPASS_ADMIN=1`：CDP 的 `Network.setExtraHTTPHeaders` 不作用于 Service Worker 脚本请求，而真实 fnOS 前置网关会为所有请求注入 `X-Trim-*` 身份头。浏览器仍以 `127.0.0.1` / `localhost` 双 origin 访问同一网关。首页 favicon 404 为上游未提供的资源，非适配层问题。

## 19. v2.6.7-1：B0–B3 审查修复（2026-12-23）

### 19.1 范围

仅适配层与仓库脚本修复，上游仍为 OpenCode 2.6.7；包内代码变化 → 应用/FPK 版本 `2.6.7-1`。B0 保护签名包并让 `verify-fpk` 真正校验 `checksums.json`/manifest md5；B1 从 HEAD 重建 unsigned 并比对包内文件与源码；B2 固定 fnpack 哈希、收敛 CI 权限、加 staging 路径保护；B3 密码轮换、日志脱敏、请求体/用户标识/来源校验。

### 19.2 验证

| 项 | 结果 |
| --- | --- |
| 网关集成测试 | `node --test tests/gateway/*.test.mjs`：**19/19 通过**（新增密码轮换/env 清理、日志脱敏、超限请求体 413、缺 userid 拒绝、跨应用 Referer 拒绝） |
| 清理脚本回归 | `tests/scripts/clean.test.sh`：**13/13**（signed 默认全保留、缺 version/baseline 不一致失败且不删除、`--prune-signed` 仅归档） |
| 篡改包回归 | 未篡改 signed 包通过；篡改 `cmd/config_init`、夹带未覆盖成员、篡改 `app.tgz` 内网关均被拒绝 |
| x86 unsigned | `dist/opencode-fnos-x86-v2.6.7-1-oc-2.6.7-unsigned.fpk`，**132,057,329 B**，SHA256 `1c116947eafde802eeae243f7b06b11677f6819b5b7a0682b2b65a80501273a0`；`verify-fpk` 通过（含源码比对） |
| arm unsigned | `dist/opencode-fnos-arm-v2.6.7-1-oc-2.6.7-unsigned.fpk`，**131,231,622 B**，SHA256 `bb40831ad7c78b509d5dcae9f384cc2eaad27b6c5f7e5da28e6e2a3f3605e07e`；`verify-fpk` 通过（含源码比对） |
| 可复现构建 | 两次构建 app.tgz 内容完全一致，但 fnpack 以构建时刻写 tar mtime（132,149,137 vs 132,149,139 B）→ **不可复现**；已固定 `builtAt`/`SOURCE_DATE_EPOCH` 并声明，signed 产物必须归档 |
| e2e（Chromium 1255） | `tests/e2e/ui-settings-sync.mjs`：隔离网关 + mock 上游 + 双 origin；A（`127.0.0.1`）写入设置并落盘 NAS 快照（uid 1000），B（`localhost`）`applied=true` 且恢复 `settings.v3` 与自定义键；两页无异常/无 4xx（仅浏览器自动请求的 favicon 404） |
| x86 signed | `sign-build/opencode-fnos-x86-v2.6.7-1-oc-2.6.7-signed.fpk`，**132,061,137 B**，SHA256 `892d4624e80fa56cf05a7833012941c17384136753bdb5eb1c2b9eaf42029d20`；`verify-fpk --require-signature` 通过（checksums 22/22、manifest md5、证书匹配；RSA 签名由应用中心解析） |
| arm signed | `sign-build/opencode-fnos-arm-v2.6.7-1-oc-2.6.7-signed.fpk`，**131,233,101 B**，SHA256 `db3015d6341486e61fe730ea41a7d2b9a673c95f99940e3d45ef3abf0f531a81`；同上通过 |
| signed 备份 | 2.6.7-1 signed 已复制到云存储备份目录并与 2.6.7 及更早的 6 个包放在同一位置；远端 SHA256 复核 **8/8 一致** |
| 真机 | x86 已安装运行 **2.6.7-1**（2026-12-23 20:37；已装清单与包内哈希核对一致），功能清单待逐项勾选；ARM 仍无设备 |
| 真机异常修复 | 2026-12-25：webnovel 会话中两个子代理（49h/16h）重启后仍显示运行中；只读诊断确认 `job` 表 2 行 `running` 与 `session_part` 残留状态，执行 `fix-stuck-subagents.sh`（整库备份/停服/置终态）后用户确认已停止，进程 15:11 重启、无挂死子进程，会话与项目文件未动 |

### 19.3 未完成 / 限制

- **ARM 真机**：无 ARM 设备，arm 包只做哈希、ELF AArch64、FPK 校验；不得据此提交 ARM 商店包。
- **真机 x86 2.6.7-1**：已安装并运行（2026-12-23 20:37，包内哈希核对），功能验收清单待逐项完成；此前 2.6.7（13:33）亦曾安装运行，2.6.6-2 的终端修复已由用户确认。
- **2.6.7 发布**：signed 包已生成并通过校验（`sign-build/`），GitHub Release 尚未发布 `v2.6.7`。
- **多浏览器**：只在 Chromium 1255 上验证；Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+ 的最低版本来自上游说明，未逐一实测。

## 20. v2.6.7-2：修复设置跨地址同步回归（2026-12-26，当前）

### 20.1 根因

用户真机确认 2.6.7-1 的“设置跨地址同步”失效。真实上游 OpenCode 2.6.7 的 HTML 带 `<meta name="referrer" content="no-referrer">`（已用隔离上游二进制实测响应头与 HTML 确认），因此页面内 `fetch` 发出的适配层写请求**不带 Referer**；2.6.7-1 的 `isAdapterRequestFromApp` 要求 Referer 必须属于 `/app/opencode-fnos`，导致所有 `PUT /app/opencode-fnos/__gateway/ui-settings` 被 403 拒绝，NAS 快照从未写入。用镜像真实 HTML（含 no-referrer meta）的 mock 上游 + Chromium e2e 复现，网关日志连续出现 `ui-settings write without app referer rejected {"referer":null,"adapter":"ui-sync"}`。

### 20.2 修复

- 适配层写端点（`ui-settings`、`restart`）改为校验注入脚本必带的 `x-fnos-adapter` 自定义头（`ui-sync` / `ui-restart`）；若请求带 Referer，仍要求其路径属于本前缀，带他应用 Referer 仍拒绝。
- 网关测试新增：无 Referer 接受、缺 `x-fnos-adapter` 头拒绝、带他应用 Referer 拒绝；e2e mock 上游加入 no-referrer meta 防止回归。
- 包内代码变化 → 版本升至 `2.6.7-2`；双架构 unsigned 重建并校验。

### 20.3 验证

| 项 | 结果 |
| --- | --- |
| 网关集成测试 | `node --test tests/gateway/*.test.mjs`：**21/21 通过** |
| e2e（Chromium 1255） | 镜像上游 no-referrer 的 `tests/e2e/ui-settings-sync.mjs` 通过；使用真实上游 2.6.7 二进制的 `tests/e2e/ui-settings-sync-real.mjs` 也通过（A 保存快照、B `applied=true` 并恢复 `settings.v3` 与自定义键，页面无错误） |
| x86 unsigned | `dist/opencode-fnos-x86-v2.6.7-2-oc-2.6.7-unsigned.fpk`，**132,057,765 B**，SHA256 `8db814742f05792b7e5b456330c674d22b88c76e3d13b948289aecd25b7717a8`；`verify-fpk` 通过（含源码比对） |
| arm unsigned | `dist/opencode-fnos-arm-v2.6.7-2-oc-2.6.7-unsigned.fpk`，**131,228,217 B**，SHA256 `51acaac06698eec7eb79fe6422d359651477fc2df626b1eda81e8e2ded9b1e28`；`verify-fpk` 通过（含源码比对） |
| x86 signed | `sign-build/opencode-fnos-x86-v2.6.7-2-oc-2.6.7-signed.fpk`，**132,061,342 B**，SHA256 `cf47877ec54c846022c71d546e73c2f317f07dfc53af5c9a23304ee29978a50d`；`verify-fpk --require-signature` 通过（checksums 22/22、manifest md5、证书匹配） |
| arm signed | `sign-build/opencode-fnos-arm-v2.6.7-2-oc-2.6.7-signed.fpk`，**131,234,696 B**，SHA256 `47fdf2a0d01a398d32f242a38fdccf58758bed82a7eda7a21f4a467b5a494e18`；同上通过 |
| 真机（2.6.7-2，2026-12-26） | 已安装运行（16:22 上线；包内网关哈希与仓库一致）；用户确认**设置跨地址同步已修复、重启自启动正常**；终端可打开并输入、会话消息可发送、媒体面板可加载、Service Worker 正常、授权目录可读写、中文文件名正常、应用中心与向导文案正常 |
| 旧版本清理 | 2026-12-26 起不再备份/归档旧版本；`build-fpk.sh` 自动清理旧 unsigned、`sign.sh` 自动清理旧 signed（`scripts/prune-old-versions.sh`，回归 13/13）；当前仅保留 2.6.7-2 signed/unsigned |
| GitHub Release | [`v2.6.7-2`](https://github.com/lujih/fnos-opencode/releases/tag/v2.6.7-2) 已发布：x86/arm unsigned + `SHA256SUMS.txt`（由 tag `v2.6.7-2` / `6786ad4` 触发；仅 unsigned，无 signed） |

### 20.4 未完成 / 限制

- 模型对话、CLI/浏览器兼容最低版本矩阵、升级后端口/数据保留未逐项确认。
- 跨应用同源 CSRF 的残余风险仍存在：上游 no-referrer 使 Referer 不可依赖，`x-fnos-adapter` 头可被同源其他应用脚本伪造；已记录为已知限制。
