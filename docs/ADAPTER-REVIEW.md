# 飞牛适配层审查与优化

> 当前版本 **v2.6.6 / OpenCode 2.6.6** 的状态见 [STATUS.md](STATUS.md) 与 [VALIDATION.md](VALIDATION.md) §15；本文 §14 为 v2.6.5-1（适配层安全与生命周期修复）审查，§13 为 v2.6.5（版本对齐、元数据与重建包）；§12 为 v2.2.0（上游同步、浏览器兼容扩展、反向代理修复）；§11 为 v2.1.0/2.6.3、§10 为 v2.0.3、§9 为 v2.0.2、§8 为 v2.0.1、§7 为 v2.0.0 记录；§1–§6 为 v1.0.17–v1.0.20 历史审查记录。

> 范围：`gateway-proxy.mjs`、`cmd/*`、打包/签名脚本、manifest/wizard/i18n；**不涉及上游 OpenCode 代码/二进制**（见 `UPSTREAM-INTEGRITY.md`）。

## 1. 审查结论

| 维度 | 结论 |
| --- | --- |
| 上游一致性 | 二进制/版本与上游一致；UI 仅官方 `--base` 构建；无 patch/源码副本 |
| 入口与鉴权 | 统一网关 + 仅管理员；健康检查公开、管理接口需 `X-Trim-Isadmin` |
| 路径安全 | 解码校验 + 转发前按段 percent-encode；静态目录边界校验 |
| 子进程 | PATH/环境收敛；不继承 fnOS/wizard 敏感变量；PID/孤儿回收 |
| 生命周期 | start/stop/status 幂等；status 只依赖进程/socket；端口冲突自愈 |
| 日志 | 5MB 轮转（保留 1 份）；错误写入 `TRIM_TEMP_LOGFILE` |
| 发布门禁 | 构建/签名前校验二进制 SHA256、UI 基址、无 patch；包内写 `UPSTREAM-INFO.json` |

## 2. 本次修复/优化

| # | 项 | 修改 |
| --- | --- | --- |
| 1 | 健康检查 | `GET /__gateway/health` 不再要求管理员头（仅返回 gateway/upstream 状态），便于应用中心/监控探活；`about/diagnostics/restart` 仍需管理员 |
| 2 | 重启 CSRF | `POST /__gateway/restart` 校验 `Origin` 与 `Host` 同源；跨站请求 403 |
| 3 | 日志轮转 | 启动时 `gateway.log > 5MB` 轮转为 `.1`（只保留 1 份） |
| 4 | 子进程环境脱敏 | upstream 子进程删除 `TRIM_*`、`wizard_*` 环境变量，避免 API token/向导密钥泄露给 AI shell |
| 5 | 优雅关闭 | shutdown 调用 `server.closeAllConnections()`，避免 SSE/WS 长连接阻塞停止 |
| 6 | 诊断增强 | `/__gateway/diagnostics` 增加 upstream `attempts/lastError` |
| 7 | 启动就绪 | `cmd/main` 就绪等待 40s→**60s**（首次启动/DB 迁移） |
| 8 | 端口健壮性 | 校验端口为 1–65535；非法值回退 4096；占用自动切换 |
| 9 | 进程组停止 | stop 先读 PGID，仅当网关是组长时按组终止，否则只杀 PID（避免误伤） |
| 10 | 发布门禁 | `build-fpk.sh`/`sign.sh` 校验二进制 SHA256 与 `docs/upstream-baseline.json`；生成包内 `server/UPSTREAM-INFO.json`；`verify-fpk.sh` 校验元数据与 UI 基址 |

## 3. 验证记录

- 健康检查：无管理员头 `health=200`；`about=403`（管理接口仍受保护）；
- 重启：恶意 Origin `403`，同源 Origin `202`；
- 中文路径：`/api/fs/read/%E6%80%BB%E7%BA%B2.md` → `200` 且内容正确；
- 子进程环境：`TRIM_API_TOKEN`/`wizard_api_key` 未出现在 opencode 进程环境；
- 日志：6MB `gateway.log` 启动后轮转为 `gateway.log.1`；
- 上游一致性：包内二进制 SHA256 与上游基线一致（见 `UPSTREAM-INTEGRITY.md`）。

## 4. 保留的两个打包例外

1. UI 使用上游官方 `--base=/app/opencode-fnos/` 构建（不改源码）；
2. 禁用自更新（`OPENCODE_DISABLE_AUTOUPDATE=1` + `update:"disable"`，上游支持的运行时配置）。

除上述外，不得修改上游代码/二进制/数据库。


## 5. v1.0.19：界面设置自动同步（设置同步桥）

- 背景：OpenCode Web UI 的界面偏好只存浏览器 `localStorage`，按 origin 隔离；换网络/地址即回默认。
- 方案：网关在返回的 HTML 响应头部注入同源适配脚本（上游文件零修改），启动前从 NAS 快照恢复 `localStorage`，运行中自动回写；服务端按 `X-Trim-Userid` 存 `PKGVAR/settings/ui-<uid>.json`。
- 范围：`settings.v*` + 非敏感 `opencode.global.dat:*`；排除 `server`、`workspace.*`、`draft.*` 等；服务端合并写入，空本地状态不会抹掉 NAS 快照；离线 `dirty` 本地优先。
- 校验：上游磁盘 `index.html` 哈希与 `BUILD-INFO.json` 一致且无注入标记；包内 UI 文件哈希校验；二进制仍与上游一致。
- 测试：127.0.0.1 设置 → localhost 自动恢复；清空 localStorage 后重载恢复；字号修改跨 origin 保持；排除键不入快照；空状态防护；无 CSP/运行时报错。


## 6. v1.0.20：i18n 占位符防回归

- 现象：升级向导显示 `${upgrade.portAutoTip}` 字面量（`[upgrade]` 缺对应键）。
- 修复：补齐中英文 `upgrade.portAutoTip`；`dev-check.sh` 新增 wizard/manifest 全部 `${section.key}` 占位符校验；`build-fpk.sh` 与 `sign.sh` 强制执行 dev-check。
- 验证：包内 upgrade wizard + i18n 校验通过；`dev-check` 输出全部 OK。


## 7. v2.0.0：OpenCode 2.6.1 同步适配审查（当前）

### 范围与上游一致性

- 只改飞牛适配层：`packages/opencode-gateway/gateway-proxy.mjs`、`apps/opencode-fnos/cmd/main`、构建/校验/签名脚本、文档；**上游 OpenCode 2.6.1 源码/二进制/内置 UI 文件均未修改**；
- 上游基线：官方归档 `opencode-linux-x64-baseline.tar.gz`（SHA256 `90802c57…`）；解包二进制 SHA256 `25c545e4…` 与 npm 包内二进制一致；版本 `v2.6.1`；
- 例外从三个减少为两个：**禁用自更新**、**网关 HTML 响应注入设置同步脚本**；旧 `--base` 静态 UI 构建例外随 2.6.1 内置 Rune UI 移除。

### 适配层变更

| # | 项 | 修改 |
| --- | --- | --- |
| 1 | 上游 UI 反代 | 2.6.1 的 Rune UI 内置于二进制并由 `opencode serve` 提供；网关对所有非本地路径反代（UI 资源、`sw.js`、API、WS/SSE），移除静态 UI 托管与 `OPENCODE_UI_DIR` 依赖 |
| 2 | 无尾斜杠挂载 | `GET /app/opencode-fnos` → 308 `/app/opencode-fnos/`（相对 URL 正确解析，符合上游 boot 约定） |
| 3 | HTML 注入 | 上游 2.6.1 HTML 无显式 `<head>`；注入兼容 `<head>` 或 `<html>` 后插入，保持先于 `boot.js` 执行；重算 `content-length`、移除 ETag；不改磁盘/二进制 |
| 4 | 编码/压缩 | 静态资源透传浏览器 `Accept-Encoding`（上游 gzip/br 透传）；API/HTML 强制 `identity`；保留原路径 percent-encode 修复、管理员/同源校验 |
| 5 | 设置同步范围 | 更新为 2.6.x 键：`opencode.global.dat:*`、`opencode-color-scheme`、旧裸 `settings.v*`（供迁移）；排除 `server`、`home.servers`、`prompt-history.v1`、`tips.queue`、`plugin.*`、`command.catalog.*`、`rune.launch.*`、`opencode.settings:*`、`opencode.window.*`、`opencode.tabs.live.*` |
| 6 | 构建/发布 | 移除 Bun/UI 构建脚本与 `server/ui`；`verify-fpk.sh` 拒绝含 `server/ui` 的包；校验包内二进制 SHA256 与 `UPSTREAM-INFO.json`；归档与二进制基线写入 `docs/upstream-baseline.json` |
| 7 | 数据安全 | 设置快照仍按 UID 隔离 0600、合并写入、空状态防误清；2.5.1 裸 `settings.v3` 经上游迁移到 `opencode.global.dat:settings.v3` 后被同步 |

### 验证摘要

- 包 130,530,480 B（无静态 UI；原 ~177 MiB 降至 ~124.5 MiB）；
- `dev-check.sh`、`verify-upstream-integrity.sh`、`verify-fpk.sh` 通过；`build-fpk.sh` 成功；
- Chromium 160（headless）经网关 `/app/opencode-fnos/` 加载 Rune UI：无 console/CSP/网络错误；`boot.js`/`app_bg.wasm`/snippets/`sw.js` 正常；无管理员 403；
- 设置同步：`opencode.global.dat:theme=dark` 在 127.0.0.1 写入 → localhost 自动恢复 `data-scheme=dark`；清空 localStorage 重载恢复；空状态不覆盖 NAS；旧 `settings.v3` 迁移并同步回写；
- 排除键 PUT 验证不进入快照；跨站 PUT 403；`health` 公开，`about`/UI 需管理员；
- **浏览器要求**：上游 2.6.1 Rune UI 需 JSPI（Chrome/Edge 137+、Firefox 153+、Safari 27+、iOS 27+）；未满足时上游自身显示升级浏览器页；旧手机浏览器可能不兼容，需在真机确认。

### 结论

适配层审查通过；上游一致、无 patch/无静态 UI；可签名提交。上线前需完成真实 fnOS 与用户浏览器兼容性验收。


## 8. v2.0.1：fnOS 统一网关同源凭据修复（当前）

### 问题与根因

- 真机安装 2.0.0 后打开应用，Rune UI 壳加载但显示“无法连接到 OpenCode … 没有响应”（上游 `rune.home.noServer.remoteTitle/remoteDescription`）；
- 根因：OpenCode 2.6.1 Rune UI 的同源 API `fetch` 使用 `credentials: "omit"`（不带 Cookie）；fnOS 统一网关凭 NAS 会话 Cookie 鉴权并注入 `X-Trim-Isadmin/Userid`。无 Cookie 的 API/WS 请求无法通过网关（本地模拟网关复现：API 请求 `cookie=false` → 401）；
- 与上游 2.6.1 UI 文件/二进制无关；HTML/JS 导航请求默认带 Cookie，故 UI 壳能加载。

### 修复（仍不修改上游）

- 在网关**响应注入**的适配脚本最前面加入同源凭据 shim：包装 `window.fetch`，仅当请求 URL 与 `location.origin` 同源时强制 `credentials: "same-origin"`；跨源请求不改；不读取/转发 Cookie 值；标记 `window.__FNOS_UI_CREDENTIAL_SHIM__ = true`；
- 该 shim 与设置同步脚本共用同一注入脚本，仍属于“网关 HTML 响应注入适配脚本”例外（未新增上游修改；无静态 UI）；
- `sign.sh` / `verify-fpk.sh` 增加 `FNOS_UI_CREDENTIAL_SHIM` 特性检查；版本升至 2.0.1；i18n changelog 更新。

### 验证

| 项 | 结果 |
| --- | --- |
| 模拟 fnOS 网关（仅带 `fnos_session=1` Cookie 时注入 `X-Trim-*`） | 修复前 API 请求 `cookie=false` → 401，UI 显示无法连接；修复后同源 `fetch` 带 Cookie、`/api/info` 等 200，UI 完整加载 |
| WebSocket | 修复后 `api/experimental/client-mcp` 升级 `cookie=true`；PTY 经直连网关 WS 测试收发 `PTY_OK_261` |
| 设置同步 | 2.0.1 的 `theme=dark` 跨 origin 恢复、清缓存恢复、旧 `settings.v3` 迁移回归保持通过（模拟 fnOS 网关上亦验证） |
| 包 | 130,532,941 B；SHA256 `d84985ae1c874136ccfbc94eece64a9797e0acee34c4143ab7655a96b3ff695a`；`dev-check`/`verify-upstream-integrity`/`verify-fpk` 通过 |
| 未完成 | 真实 fnOS 安装 2.0.1 复验、真实浏览器 JSPI 兼容性、签名 |

### 结论

2.0.1 修复真实 fnOS 统一网关下的 API 鉴权路径；仍不改上游文件，仅扩展响应注入适配脚本（同源凭据 shim）。可签名提交；上线前需真机复验。


## 9. v2.0.2：fnOS 网关 Host 改写导致设置保存被误拒（当前）

### 问题

- 真机 2.0.1：在 IPv6 直连地址改偏好设置后，同地址可持久化，但 HTTPS FN Connect 地址不同步；`gateway.log` 无 `ui settings saved`，`PKGVAR/settings` 目录不存在（设置从未保存到 NAS）；
- 根因：fnOS nginx 对 `/app/` 设置 `Host $host`（去掉端口），`trim_http_cgi` 还可能进一步改写 Host；2.0.1 的 `isSameOriginRequest` 直接比较 `Origin.host` 与 `Host`，IPv6 直连 Origin 带 `:5666` → 403；每个 origin 只剩浏览器 localStorage。

### 修复（不修改上游）

- `isSameOriginRequest`：接受 `Sec-Fetch-Site: same-origin`（浏览器不可伪造）、注入脚本的 `X-Fnos-Adapter: ui-sync|ui-restart` 头（跨源需 CORS 预检而网关不授权）、或 Origin 与 Referer 同源且 Referer 在应用前缀下；跨站/同站异源仍 403 并记 WARN（origin/host/site/adapter）；
- 注入脚本：保存请求带 `X-Fnos-Adapter: ui-sync`；`pagehide` 用带自定义头的 fetch keepalive（弃用 sendBeacon）；恢复页重启带 `X-Fnos-Adapter: ui-restart`；保存失败输出 console warn；
- 冲突：meta 增加 `dirtyAt`；若 NAS 快照 `savedAt` 晚于本地 `dirtyAt`，采用 NAS 快照（旧版多地址遗留 dirty 不再互相覆盖）；较新本地修改仍优先上传；
- 版本 2.0.2；`sign.sh`/`verify-fpk.sh` 增加 `x-fnos-adapter` 检查。

### 验证

| 项 | 结果 |
| --- | --- |
| 模拟 fnOS 网关（仅 Cookie 时注入 `X-Trim-*`；Host 去端口） | 无适配器头且 Host 去端口 → 403；2.0.2 脚本请求（带 `X-Fnos-Adapter`）→ 200，`ui settings saved`，生成 `settings/ui-1000.json` |
| `X-Fnos-Adapter`（无 Sec-Fetch-Site、Host 去端口） | 200（自定义头被转发；跨源预检不授权） |
| Host 去端口 + 应用前缀 Referer、无自定义头 | 200 |
| 跨站 `Origin: http://evil.example` + `Sec-Fetch-Site: cross-site` | 403，WARN 记录 |
| 同站异源（不同端口）+ `Sec-Fetch-Site: same-site` | 403 |
| 双 origin（`127.0.0.1:8130` / `localhost:8130`） | A 切换自动接受=开、显示智能体=关 → 快照含 `settings.v3`/`rune.settings`；B 打开 `applied=true`，开关一致 |
| 旧版遗留 `dirty=true, dirtyAt=0` + 旧 `settings.v3` | 打开后 `applied=true`，采用较新 NAS 快照（自动接受=开） |
| 包 | 130,538,239 B；SHA256 `f099f2b36e844ce40cf70293c6df7e0f5cc3dd60abfd521d5e97efc662a70444`；`dev-check`/`verify-upstream-integrity`/`verify-fpk` 通过 |
| 未完成 | 真机安装 2.0.2 复验（先原地址打开 2–3 秒再换地址）、签名、商店上传 |

### 结论

2.0.2 修复 fnOS 统一网关 Host 改写造成的设置保存 403；仍不改上游文件，仅适配脚本与网关同源校验；可签名提交。


## 10. v2.0.3：会话媒体 `session_asset` 默认启用（当前）

### 问题

- 真机 2.0.2：会话右侧 Media 面板显示 “Couldn't load session media. Check the connection and the server's session_asset setting.”；
- 上游 OpenCode 2.6.1 的会话资产接口 `GET /api/experimental/session/:id/asset` 受实验开关 `session_asset` 控制，**正式版默认关闭**，关闭时返回 503 `Session assets are off. Turn on the session_asset flag.`；
- 本应用启动上游时 `OPENCODE_CONFIG_CONTENT` 仅含 `{"update":"disable"}`；不是网关鉴权/路由/浏览器问题。

### 修复（上游支持的配置项，不改上游文件）

- `buildConfigContent()` 默认返回 `{"update":"disable","experimental":{"session_asset":true}}`；
- 该开关是上游官方配置项（`experimental.session_asset` 或 `OPENCODE_FLAGS=session_asset` 的等价配置）；启用后会话资产 API 200、Media 面板可加载；
- 如要在回复时间线中直接展示媒体，仍需在应用内「设置 → 实验 → 时间线中的媒体」开启上游客户端实验显示项（非服务器开关）。
- 版本 2.0.3；`sign.sh` / `verify-fpk.sh` 特性检查增加 `session_asset`。

### 验证

| 项 | 结果 |
| --- | --- |
| 默认上游（临时目录） | 创建会话后 `/api/experimental/session/<id>/asset` → 503 `Session assets are off. Turn on the session_asset flag.` |
| 上游 + `experimental.session_asset:true` | 同请求 → 200 `{"data":[],"cursor":{},"counts":null}` |
| 2.0.3 网关 + 2.6.1 上游（隔离目录） | 上游子进程 env 中 `OPENCODE_CONFIG_CONTENT` 含 `experimental.session_asset:true`；经网关创建会话后 asset 接口 → 200；根页面 → 200 |
| 回归 | `dev-check`/`verify-upstream-integrity`/`verify-fpk` 通过（含 `session_asset`）；2.0.2 设置同步逻辑未改动 |
| 包 | 130,538,891 B；SHA256 `a69da886f3d163731878a2d27c61f56f9d3730b8204b1c8583eeb52af2950e1a` |
| 未完成 | 真机 2.0.3 安装后打开含媒体会话确认 Media 面板渲染；签名/商店上传 |

### 同版本说明

- 2.0.2 真机确认：gateway.log 出现 `ui settings saved {"uid":"1000","keys":8,...}`（13:17–13:19 多次），设置写入 NAS 快照成功；2.0.3 保留该修复。
- 结论：2.0.3 通过上游支持配置启用 `session_asset`，修复会话媒体 503；可签名提交。


## 11. v2.1.0：OpenCode 2.6.3 + x86/ARM64 + Web UI panic 修复（当前）

### 问题与上游变化

- 真机 2.0.3（OpenCode 2.6.1）在 FN Connect 会话页出现 “OpenCode ran into a problem”，panic `range end index 317 out of range for slice of length 316`；属上游 Rune Web UI 运行时越界 panic（同 #72121 类），非网关/网络问题；
- OpenCode 2.6.3 release notes：“Web UI auth and crash fixes”：
  - #72149/#72181：Web UI 原生以 same-origin 发送 fetch 凭据（支持会话 Cookie 反向代理），原 2.0.1 的 `window.fetch` 凭据 shim 不再需要；
  - #72160（Rune pin `4c14c01bdb`）：修复 `PaintKeep/CyclePaint` 跨绘制遍历状态导致的越界 panic（关闭 #72121）；
  - #72165：启动 Wasm 预热在 headless/崩溃循环下的保护；
- 用户提供的 x86 / arm64 归档在 `.cache/`，与官方 `v2.6.3 SHA256SUMS` 一致。

### 2.1.0 变更

| # | 项 | 修改 |
| --- | --- | --- |
| 1 | 基线 | `docs/upstream-baseline.json` 改为分架构：x86 `opencode-linux-x64.tar.gz`（`26959fd6…`）/ 二进制 `ad17f724…`；arm `opencode-linux-arm64.tar.gz`（`f540910c…`）/ 二进制 `66fcf3d8…`；`BASELINE=2.6.3` |
| 2 | 移除凭据 shim | 网关注入脚本不再包装 `window.fetch`（无 `nativeFetch`/`__FNOS_UI_CREDENTIAL_SHIM__`），仅保留设置同步与 `X-Fnos-Adapter` 写入校验头；`verify-fpk`/`sign.sh` 特性检查同步移除旧标记 |
| 3 | 分架构构建 | 新增 `scripts/stage-app.sh <x86|arm>`；`fetch-upstream.sh <ver> [all|x86|arm]` 支持 `.cache`；`build-fpk.sh --arch all`；`verify-fpk.sh` 按 manifest `platform` 校验架构化 `UPSTREAM-INFO.json` 与二进制；`sign.sh` 一次签两架构；`clean.sh`/CI/Release 双架构 |
| 4 | 保留修复 | 设置跨地址同步（Sec-Fetch-Site/适配器头/Origin-Referer、dirtyAt 冲突）、`experimental.session_asset` 默认启用（2.6.3 仍默认关闭）、无静态 UI、上游配置/注入两例外 |
| 5 | 版本/文档 | FPK 2.1.0；manifest/i18n/README/架构/安全/隐私/用户手册/开发/发布/上架材料/图表/CI 更新；`UPSTREAM-INFO.json` 不再由仓库跟踪 |

### 验证

| 项 | 结果 |
| --- | --- |
| 官方归档/二进制 | x86/arm64 归档均与官方 SHA256SUMS 一致；x86 二进制 `opencode v2.6.3`；arm64 ELF AArch64；`fetch-upstream.sh 2.6.3 all` 通过 |
| 构建/校验 | `stage-app.sh`、`build-fpk.sh --arch all`、`verify-fpk.sh` 两包通过；x86 130,752,692 B（SHA `807f68d3…`）、arm 129,916,388 B（SHA `cd90c679…`） |
| 2.6.3 + 无 shim 反代 | 模拟 fnOS 网关（Cookie 门控 + Host 去端口）+ Chromium 160：UI（Home）完整加载，99 个请求全部 `cookie=true`、0 失败；`__FNOS_UI_CREDENTIAL_SHIM__` undefined；`/api/session/active`、`/api/info` 200 |
| 设置同步 | 两个 origin（127.0.0.1/localhost）：A 改设置 → PUT 200、`ui settings saved`（3 键/2311 B）；B `applied=true`；`settings.v3`（2163 字符）/`rune.settings` 一致；无错误 |
| 会话媒体 | 2.6.3 默认配置 asset 接口 503；2.1.0 网关配置（`experimental.session_asset:true`）经模拟网关/网关 200 |
| Web UI panic | 无法本地复现用户具体触发；依据上游 #72160（同类 #72121）与 2.6.3 release notes；需真机升级复验 |
| ARM64 | 归档/二进制哈希、ELF AArch64、FPK 结构/元数据/校验通过；**未在 ARM 真机运行** |
| 未完成 | 真机 x86 2.1.0 升级复验、ARM 真机运行、签名/商店上传 |

### 结论

2.1.0 同步 OpenCode 2.6.3 并移除过时 shim（更贴近上游原生行为）；x86/ARM64 分架构打包链路完成；真机 panic 由 2.6.3 上游运行时修复覆盖，仍需真机复验。可签名提交；ARM 需真机验证。


## 12. v2.2.0：OpenCode 2.6.5 同步与浏览器兼容扩展（当前）

### 上游变化（2.6.3 → 2.6.5）

| 变化 | 说明 |
| --- | --- |
| 浏览器支持扩展（2.6.4，重点） | Web UI 改用 standard async WebAssembly，不再要求 JSPI；最低 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（此前 2.6.1–2.6.3 要求 Chrome/Edge 137+/Firefox 153+/Safari/iOS 27+）；不支持浏览器提示本地化 |
| 同源反向代理会话过期修复（2.6.4） | 顶层页面导航 network-first（3s 超时+缓存回退，认证重定向/登录页不缓存），会话过期后不再卡在 “Connect to a server”；循环保护重载 |
| Web 粘贴（2.6.4） | Rune 运行时支持不依赖 `clipboard-read` 的原生 Web 粘贴、IME 同步/焦点恢复；缓解浏览器 clipboard-read 警告 |
| 2.6.5 功能 | 可配置发送/换行快捷键、项目侧栏操作、Markdown/HTML 全宽预览、Gemini Helium 默认、会话/终端/性能修复等 |
| 保留 | 2.6.3 原生同源凭据（#72149）、Rune 越界 panic 修复（#72160/#72165）、旧凭据 shim 移除；`session_asset` 在 2.6.5 仍默认关闭（需继续在配置中启用） |

- 上游归档：x86 `opencode-linux-x64.tar.gz`（129,894,868 B，SHA256 `cf5c9430…`）→ 二进制 `e28957f7…`（271,182,000 B，v2.6.5）；arm64 `opencode-linux-arm64.tar.gz`（127,727,622 B，`4e0eff93…`）→ 二进制 `c8781f96…`（264,686,584 B，ELF AArch64）；缓存归档与官方 `SHA256SUMS` 一致；
- 发布方式：2026-12-20 评估启动器/运行期更新方案后，继续一包一版（每次上游同步发新 FPK），启动器方案暂不实施。

### 适配层变更

- 网关/适配脚本**无功能改动**（2.6.5 上继续使用 2.6.3/2.6.4 方案：无需凭据 shim、保留设置同步注入 + `X-Fnos-Adapter` 写入校验头、`experimental.session_asset`）；
- 版本升至 2.2.0；基线 `docs/upstream-baseline.json` 更新为 2.6.5（分架构归档/二进制哈希/大小/版本）；`.cache` 归档校验；`BASELINE=2.6.5`；i18n/文档/CI/Release 环境更新；
- 浏览器要求文档更新为 2.6.4+ 的新最低版本（移除 JSPI 要求）。

### 验证

| 项 | 结果 |
| --- | --- |
| 官方归档/二进制 | x86/arm64 归档 SHA256 与官方 `SHA256SUMS` 一致；x86 `opencode --version` = v2.6.5；arm64 ELF AArch64；`fetch-upstream.sh 2.6.5 all` 通过 |
| 构建/校验 | `stage-app`/`build-fpk --arch all`/`verify-fpk` 两包通过；x86 132,175,736 B（SHA `56e1d52c…`）、arm 131,332,832 B（SHA `425b93ec…`） |
| 2.6.5 默认配置 | `GET /api/experimental/session/<id>/asset` → 503（`session_asset` 仍默认关闭） |
| 2.2.0 网关 + 2.6.5（模拟 fnOS 网关：Cookie 门控 + Host 去端口；Chromium 160） | UI（Home）加载、设置页正常；**237 请求全部 `cookie=true`、0 失败、0 console 异常**；`__FNOS_UI_CREDENTIAL_SHIM__` = undefined |
| 设置同步 | A 改「自动接受权限/显示智能体」→ PUT 200、`ui settings saved`（3 键/2324 B）；B 打开 `applied=true`，两开关一致；`settings.v3`/`rune.settings` 在 A/B 完全相同（2164 字符） |
| 会话媒体 | 启用 `experimental.session_asset` 后经模拟网关资产接口 200 |
| 浏览器兼容 | 2.6.4 上游说明已更新最低版本；本机仅有 Chromium 160，未实际测旧版 Chrome/Firefox/Safari；需真机复验 |
| ARM64 | 归档/二进制哈希、ELF AArch64、FPK 结构/校验通过；**未在 ARM 真机运行** |
| 未完成 | 真机 x86 2.2.0 升级与多浏览器复验、ARM 真机、签名/商店上传 |

### 结论

2.2.0 完成 OpenCode 2.6.5 同步；适配层无需新改动，上游 2.6.4 的浏览器兼容与同源反向代理修复降低了旧浏览器/会话过期风险。继续一包一版，可签名提交；浏览器与 ARM 需真机验证。


## 13. v2.6.5：应用版本号与上游对齐、开发者/发布者链接（历史）

### 变更

| 项 | 内容 |
| --- | --- |
| 应用版本 | `manifest version = 2.6.5`，与上游 OpenCode 2.6.5 同步；`dev-check.sh` 与 `verify-fpk.sh` 增加强制校验（version 必须等于 upstream baseline），防止后续漂移 |
| 开发者/上游 | `maintainer = anomalyco/opencode`；`maintainer_url = https://github.com/anomalyco/opencode` |
| 发布者/打包 | `distributor = lujih/fnos-opencode`；`distributor_url = https://github.com/lujih/fnos-opencode` |
| 文档 | README、STORE-SUBMISSION、STATUS/NEXT、RELEASING、DEVELOPMENT、UPSTREAM-INTEGRITY、NOTICE 同步版本策略与链接；非官方声明保留 |
| 包 | 以 2.6.5 版本重建 x86/arm（包含更新后的 manifest 与 NOTICE）；2.2.0 为同一上游 2.6.5 的过渡构建，由 2.6.5 替代；适配层运行时代码无改动 |
| 版本号边界 | 若仅适配层修复而上游版本不变，三段式版本号不能复用 2.6.5；需另行确认修订版本方案，尽量随下一次上游版本同步合入（见 RELEASING） |

### 验证

| 项 | 结果 |
| --- | --- |
| `dev-check.sh` | `OK version`、`OK version matches upstream (2.6.5) and developer/publisher links`；i18n/docs links 通过 |
| `verify-fpk.sh`（两个包） | 通过；新增断言 manifest version=upstream、`maintainer_url`=上游仓库、`distributor_url`=本仓库 |
| unsigned 包 | x86 **132,177,522 B**，SHA256 `6323fe5d…`；arm **131,333,068 B**，SHA256 `7d7ecc4f…` |
| 上游/二进制 | x86 `e28957f7…` / arm `c8781f96…`（v2.6.5），归档与官方 `SHA256SUMS` 一致；包内二进制哈希与基线一致 |
| 功能验证 | 沿用 §12（2.6.5 + 模拟 fnOS 网关 + Chromium 160：237 请求带 Cookie；双 origin 设置同步一致；会话资产 200）；本次仅版本/元数据变更，适配层无运行时代码改动 |
| 未完成 | 真实私钥签名、真机 x86 2.6.5 升级、ARM 真机运行、真实多浏览器兼容 |

### 结论

2.6.5 完成应用版本与上游版本对齐及开发者/发布者链接修正，构建/校验通过，可签名提交；ARM 与真机待验证。


## 14. v2.6.5-1：适配层安全与生命周期修复（当前）

在 §13 的 2.6.5 基础上，按 [REMEDIATION-PLAN-2.6.5.md](REMEDIATION-PLAN-2.6.5.md) 实施修复；上游二进制仍是 OpenCode 2.6.5（未改）。

| 类别 | 修复 |
| --- | --- |
| 同源/CSRF | 代理写请求与 WebSocket 升级执行同源校验；Referer 只与可信 Host 比较，不再与请求 Origin 互相印证；WS 对无 Referer 的 fnOS 去端口 Host 做 hostname 匹配；校验后才改写 Origin |
| 进程管理 | 并发 restart 共享同一 Promise；exit handler 只处理当前子进程；`cmd/main` 用 `/proc/<pid>/cmdline` 校验网关 PID，PID 无效时不 kill；已有 socket 且 PID 无效时拒绝启动第二实例；启动就绪失败先 stop |
| 运行控制 | `stop`/`status` 不再依赖 curl/Node/密码文件；status 对非本应用 PID 返回未运行；端口上限 65535；未知命令写 `TRIM_TEMP_LOGFILE` |
| 数据清理 | 卸载 remove 删除 `settings/` 快照、pid、`settings.env`、tmp；配置文案统一“保存后重启”；密码文件为空/权限错误时失败 |
| 升级 | `upgrade_init` 先 `umask 077` 并立即建 0700 备份；`upgrade_callback` 先 `set -u`、先设 PATH 再 git 初始化 |
| 反代/头 | 前缀按段匹配；`..` 按段判断；重复 `X-Trim-*` 用 rawHeaders 拒绝；剥离 NAS Cookie、`X-Trim-*`、客户端伪造的 `Forwarded`/`X-Forwarded-*`/`X-Real-IP`；proto 仅 http/https |
| 资源/并发 | 运行期日志 5MB 轮转；stderr 独立文件；WS TCP keepalive；监听失败正确退出；设置快照按 uid 串行化+随机 tmp；HTML 5MB 上限、上游响应头 30s 超时 |
| 打包 | `licenses/Apache-2.0.txt`、`licenses/OpenCode-MIT.txt` 入包并在 NOTICE 引用；`verify-fpk --require-signature`；BASELINE/大小/版本断言 |
| 测试 | `tests/gateway/gateway.test.mjs` 13 项集成测试，CI 与 Release 均运行 |

验证：13 项网关测试通过；2.6.5 真实 UI 经模拟 fnOS 网关 + Chromium 1255（Chrome 159）：447 个请求全部带 Cookie、0 失败、0 console 异常；双 origin 设置同步一致。x86/arm 2.6.5-1 unsigned 包构建并通过 `verify-fpk`；ARM 仍无真机，仅交叉校验。

结论：2.6.5-1 修复了审查中的 P1/P2 代码问题（ARM 真机验证除外），可签名提交 x86；ARM 包保留但不得在无真机验证时提交商店。
