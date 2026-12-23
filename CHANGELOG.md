# 更新日志（Changelog）

本项目遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)；上游基线为 OpenCode **2.6.7**（应用版本号与上游同步）。
完整技术细节见 `docs/` 与 git 历史；历史逐版本验证记录已合并到 [docs/VALIDATION.md](docs/VALIDATION.md)。

## [2.6.7-1] - 2026-12-23

### Security
- 上游服务密码改为每次上游启动时轮换（原子写回 0600 文件），并从上游子进程环境移除 `GATEWAY_*`、`OPENCODE_PASSWORD_FILE`、`TRIM_*` 等无关变量（R-06）。
- 网关日志统一脱敏密码、Bearer token、`sk-*` 与 Authorization 头（R-18）。
- 超过 1 MiB 的设置请求体现在会停止读取、返回 413 并关闭连接（R-21）。
- 缺少 `x-trim-userid` 时不再共享 `default` 设置快照，写入直接拒绝（R-22）。
- 适配层写端点（设置同步/重启）要求 Referer 属于本应用路径，缓解 fnOS 应用同源下的跨应用请求（R-07）。
- `sign.sh` 改用 `fnpack build --key/--cert`，不再把私钥导入 fnpack 证书库，并校验私钥权限（R-10）。
- 构建固定 `SOURCE_DATE_EPOCH`/`builtAt` 并归一化 staging mtime；fnpack 仍写入构建时刻的 tar mtime，因此 FPK 仍不可完全复现，signed 产物必须归档（R-12）。

### Changed
- 包内代码变化，版本升至 `2.6.7-1`（上游仍为 OpenCode 2.6.7）。

## [2.6.7] - 2026-12-23

### Changed — 上游同步
- 同步 **OpenCode 2.6.7**：x86 归档 `528ca8f3…` / 二进制 `e92f7128…`；arm64 归档 `0dfa90d9…` / 二进制 `1eeba81d…`（归档大小与 SHA256 与官方 v2.6.7 GitHub 资产 digest 一致）。
- **纯上游同步**：应用/FPK 版本为 `2.6.7`（不带 `-N` 后缀）；适配层无功能改动，2.6.6-2 的网关 POST 同源判定修复与 2.6.5-1 的网关/生命周期加固全部保留。
- 2.6.7 上游变化：启动与前端包加载性能优化（核心脚本预加载、菜单/面板/对话框/设置按需加载）、更小的 Web/Desktop 包体（脚本压缩、WOFF2 字体、精简语言包/主题/图标）、插件与终端修复（含 Kitty 键盘协议、IME、后台 shell 输出保留），以及上游 UI 引擎修复。
- 浏览器最低要求沿用 2.6.4 起标准（Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI）；保留上游原生同源凭据、`experimental.session_asset` 启动配置与设置跨地址同步。

### Verification
- `fetch-upstream.sh 2.6.7 all`、`verify-upstream-integrity.sh`（x86/arm）、`dev-check.sh`、`build-fpk.sh --arch all`、`verify-fpk.sh`（两包）通过；14 项网关集成测试通过。
- x86/arm unsigned 包：x86 **132,056,083 B**（SHA256 `a2b765c1…`）、arm **131,231,778 B**（SHA256 `303be449…`）；B3 升版后由 [2.6.7-1] 的 unsigned 包取代。
- Chromium 1255 + CDP 双 origin：A 64 个应用请求 / B 56 个应用请求，无 4xx/5xx、0 console 错误；Service Worker `activated`；B 设置同步 `applied=true`，自定义键与 `settings.v3` 均恢复。
- ARM64 仍仅交叉校验（哈希/ELF/FPK），无 ARM 真机；x86/arm signed 包已生成并通过 `verify-fpk --require-signature`（x86 `a89c4ee1…`、arm `f5c57dda…`）；x86 真机已安装并运行 2.6.7（2026-12-23，功能验收待完成）；商店提交待完成。

## [2.6.6-2] - 2026-12-22

### Fixed
- **fnOS 统一网关下 POST 被误判为跨站（403）**：fnOS nginx 以 `Host $host` 转发（端口被去掉），并可能剥离 `Sec-Fetch-Site`。`isSameOriginRequest()` 现在在 Host 无端口时接受主机名匹配的 Origin；Host 带端口时仍要求端口完全一致；显式 `Sec-Fetch-Site: cross-site` 仍拒绝。
- 保留 opt-in 请求诊断日志（`OPENCODE_FNOS_DIAG=1`），正式包默认关闭；`cmd/main` 不再默认开启。

### Verification
- 2.6.6-1 真机诊断日志确认根因：terminal/prompt/client-mcp 等 POST 均为 `host=192.168.3.57`、`origin=http://192.168.3.57:5666`、`site=""`、Cookie 与 X-Trim 身份头存在、`status=403`、`reason=cross-origin`；同页 GET 均 200。
- 新增网关集成测试：port-less Host + 匹配 Origin + 无 Sec-Fetch-Site → **200**；显式 cross-site Origin → **403**；14/14 通过。
- x86/arm 2.6.6-2 unsigned 包：x86 **132,615,788 B**（SHA256 `2944bb5f…`）、arm **131,784,922 B**（SHA256 `397c0514…`）；`verify-fpk` 通过。

## [2.6.6-1] - 2026-12-22

### Added — 诊断
- **诊断构建**：设置 `OPENCODE_FNOS_DIAG=1` 时，网关向 `/tmp/opencode-fnos-request-diag.log` 追加脱敏请求记录（method/path/host/origin/sec-fetch-site、Cookie 与 X-Trim 身份头是否存在、状态码、拒绝原因、耗时）；**不记录头部值**，文件 0644，超过 2 MB 轮转。
- 用于定位终端创建/消息发送 POST 被 403 的问题；`cmd/main` 在本诊断版设置 `OPENCODE_FNOS_DIAG=1`。

### Verification
- 本地隔离网关：正常 POST 200；缺管理员头 → 403 `reason=admin-only`；Host 去端口 + Origin 带端口且无 `Sec-Fetch-Site` → 403 `reason=cross-origin`；诊断日志字段正确且无敏感值。
- 13 项网关集成测试通过；x86/arm 2.6.6-1 unsigned 包构建并通过 `verify-fpk`：x86 **132,614,826 B**（SHA256 `a6201a0a…`）、arm **131,785,366 B**（SHA256 `0f724a2f…`）。
- 本版为诊断构建，不含 403 根因修复；确认日志后再发正式修复版。

## [2.6.6] - 2026-12-21

### Changed — 上游同步
- 同步 **OpenCode 2.6.6**：x86 归档 `66c93950…` / 二进制 `5328c434…`；arm64 归档 `503b9673…` / 二进制 `d5eb9afd…`（归档大小与 SHA256 与官方 v2.6.6 GitHub 资产 digest 一致）。
- **纯上游同步**：应用/FPK 版本为 `2.6.6`（不带 `-N` 后缀）；适配层无功能改动，2.6.5-1 的网关/生命周期加固全部保留。
- 2.6.6 上游变化：Web/远程服务器的实验性 GUI 插件、侧栏 Pinned/Projects 分组与表头、媒体面板无限滚动，以及启动/滚动/流式渲染性能和 WebGPU 双源混合、ARM64 JSON 解码等修复。
- 浏览器最低要求沿用 2.6.4 起标准（Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI）；保留上游原生同源凭据、`experimental.session_asset` 启动配置与设置跨地址同步。

### Verification
- `fetch-upstream.sh 2.6.6 all`、`verify-upstream-integrity.sh`（x86/arm）、`dev-check.sh`、`build-fpk.sh --arch all`、`verify-fpk.sh`（两包）通过；13 项网关集成测试通过。
- x86/arm unsigned 包：x86 **132,616,938 B**（SHA256 `547cc451…`）、arm **131,783,677 B**（SHA256 `01106ae2…`）。
- Chromium 1255 + CDP 双 origin：A 79 个请求 / B 72 个请求，无 4xx/5xx、0 console 错误；Service Worker `activated`；B 设置同步 `applied=true`，自定义键与 `settings.v3` 均恢复。
- ARM64 仍仅交叉校验（哈希/ELF/FPK），无 ARM 真机；2.6.6 签名、真机复验与商店提交待完成。

## [2.6.5-1] - 2026-12-21

### Changed — 版本策略
- 应用/FPK 版本改用“上游基线段 + 适配层构建号”：`2.6.5-1` 基于 OpenCode 2.6.5；`dev-check.sh`/`verify-fpk.sh` 只比较基线段，Release tag 允许 `v2.6.5` 或 `v2.6.5-*`。纯上游同步仍可直接用 `X.Y.Z`。

### Fixed — 网关安全与稳定性
- 对代理的写请求和 WebSocket 升级增加同源校验；修复 Referer 回退把 Origin 与 Referer 互相比较、可被伪造的问题；校验通过后才把 Origin 改写为上游回环地址。
- 并发 `/__gateway/restart` 使用互斥 Promise；上游 exit handler 只处理当前子进程，避免把新进程置空/误报 failed。
- 路径前缀按路径段匹配（拒绝 `/app/opencode-fnosXYZ`）；`..` 只按路径段拒绝（保留 `my..file.txt`）。
- 重复的 `X-Trim-*` 头通过 `rawHeaders` 检测并返回 400；不再把 NAS 会话 Cookie、`X-Trim-*`、客户端伪造的 `X-Forwarded-For`/`X-Real-IP`/`Forwarded` 转发给上游；`X-Forwarded-Proto` 仅保留 `http`/`https`。
- 运行期日志按 5MB 轮转；网关 stderr 写入独立 `gateway.stderr.log`，不再与 gateway.log 重复；WebSocket 使用 TCP keepalive；监听失败不再被 `process.exit(0)` 掩盖；设置快照写按用户串行化并使用随机临时文件名；HTML 响应 5MB 上限、上游响应头 30s 超时；客户端断开时取消上游请求。

### Fixed — 生命周期与数据
- `cmd/main`：启动依赖检查移入 `start`；`stop`/`status` 在缺少 curl/Node/密码文件时仍可安全清理；PID 文件必须匹配 `gateway-proxy.mjs` 才视为本应用进程，避免 PID 复用误杀；已有 socket 且 PID 无效时拒绝启动第二个实例；启动就绪失败时先停止网关；端口选择上限 65535；未知命令写 `TRIM_TEMP_LOGFILE`。
- `uninstall_callback`：选择“删除数据”时同时删除 `settings/` 界面快照、pid、`settings.env` 和 tmp。
- `config_callback`：移除未使用变量；`settings.env` 写入失败时明确报错；统一“保存后重启”的文案。
- `upgrade_init`：`umask 077` 并立即创建 0700 备份目录；`upgrade_callback` 先 `set -u`、先设置运行时 PATH 再做 git 初始化。
- `install_callback`：密码文件为空或权限设置失败时安装失败；已存在的密码文件也会修正为 0600。
- `install_init`：更新磁盘估算注释为当前包体。

### Fixed — 打包与发布
- FPK 内新增 `licenses/Apache-2.0.txt` 与 `licenses/OpenCode-MIT.txt`，NOTICE 引用；`verify-fpk.sh` 强制检查。
- `verify-fpk.sh` 增加 `--require-signature`，`sign.sh` 强制签名并通过 `set -euo pipefail`；包内 `BASELINE`、归档/二进制大小与版本也与基线对照。
- Release 的 `SHA256SUMS.txt` 改用裸文件名并在发布前自检；Release 未签名时自动追加 unsigned 警告。
- `fetch-upstream.sh` 先下载到临时目录、校验后原子移动，坏缓存自动重下；修复 release 页面 URL 拼接；`find … | head` 改为 `-print -quit`。
- `clean.sh` 缺少 BASELINE 时失败而非回退旧版本；`build-fpk.sh` 先校验 `UPSTREAM` 再写 BASELINE。
- CI 只在分支 push 触发，只有 `main` push 才注入签名 secrets；Release workflow 不再覆盖受跟踪证书，并用 `trap` 清理临时私钥。

### Added
- `tests/gateway/gateway.test.mjs`：13 个网关集成测试（管理员门槛、HTML 注入、前缀边界、路径穿越、重复头、Cookie/转发头清洗、跨站 POST/WS 拒绝、同源 WS、设置快照权限、并发设置合并、并发重启）。CI 与 Release 均运行。

### Verification
- x86/arm 2.6.5-1 unsigned 包构建并通过 `verify-fpk`；x86/arm 二进制哈希与上游 2.6.5 基线一致；ARM 仍仅交叉校验（哈希/ELF/FPK），无 ARM 真机。
- 2.6.5 真实 UI 经模拟 fnOS 网关 + Chromium：447 个请求全部带 Cookie、0 失败、0 console 异常；双 origin 设置同步一致（`settings.v3` 2164 字符、两个开关一致）。
- Release 仅提供 unsigned 测试包（用户决定）；signed 2.6.5 包仍为本地产物。

## [2.6.5] - 2026-12-20

### Changed — 版本号与元数据
- **应用/FPK 版本号与上游 OpenCode 对齐**：当前 `manifest version = 2.6.5`（= OpenCode 2.6.5）；`dev-check.sh` 与 `verify-fpk.sh` 增加强制校验，后续上游同步版本同样保持一致。
- **开发者 / 发布者链接更新**：`maintainer = anomalyco/opencode`、`maintainer_url = https://github.com/anomalyco/opencode`；`distributor = lujih/fnos-opencode`、`distributor_url = https://github.com/lujih/fnos-opencode`；README/上架材料/NOTICE 同步说明。
- 这是继 2.2.0（同一 OpenCode 2.6.5 的过渡构建）之后的正式包：版本号改为与上游同步；重建 x86 / arm 两个 unsigned 包（包含 NOTICE 元数据），2.2.0 由本版本替代。
- **GitHub Actions 自动打包**：`ci.yml` 在每次 push/PR 自动构建 x86 与 arm 的 FPK（配置签名 secrets 且为 push 时签名），上传 artifact；`release.yml` 在 tag 推送时发布 Release，并校验 tag `v<version>` 与上游版本一致。
- 修复 `fetch-upstream.sh`：baseline 的 `release` 是页面地址（`/releases/tag/vX.Y.Z`），下载资产须使用 `/releases/download/vX.Y.Z/<asset>`；此前依赖本地 `.cache` 未暴露，CI 首次干净下载失败。

### Verification
- `dev-check.sh` 输出 `OK version matches upstream (2.6.5)` 与开发者/发布者链接校验；`verify-fpk.sh` 校验 manifest version=upstream 及开发者/发布者链接；`fetch-upstream`/`stage-app`/`build-fpk --arch all`/`verify-upstream-integrity` 通过。
- 新包：x86 **132,177,522 B**（SHA256 `6323fe5d…`）、arm **131,333,068 B**（SHA256 `7d7ecc4f…`）。
- OpenCode 2.6.5 功能测试沿用 2.2.0/2.6.5 验证（模拟 fnOS 网关 + Chromium 160：237 请求带 Cookie；双 origin 设置同步一致；会话资产 200）；本次仅版本/元数据变化，无适配层代码改动。

## [2.2.0] - 2026-12-20

### Changed — 上游同步（OpenCode 2.6.3 → 2.6.5）
- 同步 **OpenCode 2.6.5**：x86 归档 `cf5c9430…` / 二进制 `e28957f7…`；arm64 归档 `4e0eff93…` / 二进制 `c8781f96…`（与官方 `SHA256SUMS` 一致）；`.cache` 官方归档校验通过。
- **浏览器要求降低（2.6.4）**：Web UI 改用标准 async WebAssembly，不再要求 JSPI；最低 Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iPhone/iPad 需 iOS 17.4+）。相关文档/上架材料同步更新。
- 上游 2.6.4 修复同源反向代理/SSO 会话过期后 Web 卡在 “Connect to a server”；Web 粘贴不再依赖 `clipboard-read`；Rune IME/焦点改进。
- 上游 2.6.5 新增可配置发送/换行快捷键、项目侧栏操作、Markdown/HTML 全宽预览、Gemini Helium 默认等。
- 保留 2.6.3 的上游原生同源凭据（旧 shim 已移除）、Rune 运行时越界 panic 修复（2.6.3）、`experimental.session_asset` 默认启用（2.6.5 仍默认关闭；已验证默认 503 → 启用后 200）与设置跨地址同步。

### Changed — 构建/发布
- `docs/upstream-baseline.json`、`BASELINE`、CI/Release 环境更新为 2.6.5；x86/arm 分架构包：x86 132,175,736 B（SHA `56e1d52c…`）、arm 131,332,832 B（SHA `425b93ec…`）。
- 评估“启动器 + 运行期更新上游 runtime”方案后，决定继续**一包一版**（每次上游同步发布新 FPK）；启动器方案暂不实施。
- 适配层（网关/注入脚本）无需功能改动；继续使用 2.1.0/2.6.3 起方案。

### Verification
- 2.6.5 经模拟 fnOS 网关（Cookie 门控 + Host 去端口）+ Chromium 160：UI 正常，237 个请求全部带 Cookie、0 失败；双 origin 设置同步一致；会话资产接口 200；`verify-fpk`/`dev-check`/`verify-upstream-integrity` 通过。ARM64 仍仅交叉校验（哈希/ELF/FPK），待 ARM 真机验证。

## [2.1.0] - 2026-12-18

### Added
- **x86 + ARM64 双架构打包**：`fetch-upstream.sh` 支持 `all|x86|arm`（优先校验 `.cache/` 官方归档）；新增 `scripts/stage-app.sh` 按架构 staging（manifest `platform=x86/arm`、对应上游二进制与 `UPSTREAM-INFO.json`）；`build-fpk.sh --arch x86|arm|all`、`verify-fpk.sh`、`clean.sh`、`sign.sh`、CI/Release workflow 全部支持两个架构；产出 `opencode-fnos-{x86,arm}-*-unsigned/signed.fpk`。
- 同步 OpenCode **2.6.3**：x86 归档 `26959fd6…` / 二进制 `ad17f724…`、arm64 归档 `f540910c…` / 二进制 `66fcf3d8…`（与官方 `SHA256SUMS` 一致）。

### Fixed
- **Web UI 运行时 panic（`OpenCode ran into a problem`，`range end index 317 out of range for slice of length 316`）**：2.6.1 Rune 运行时越界崩溃；OpenCode 2.6.3 已更新 Rune 运行时（#72160，同类 #72121 panic 修复）并加固启动 Wasm 预热（#72165）。
- 2.6.3 上游原生发送同源凭据（#72149/#72181），修复会话 Cookie 反向代理；**移除 2.0.1 的 `window.fetch` 凭据 shim**（不再包装 fetch，无 `__FNOS_UI_CREDENTIAL_SHIM__`）；2.6.3 经模拟 fnOS 网关验证页面/API/WS 全部携带 Cookie。
- 保留 2.0.2 设置跨地址同步（Host 改写 CSRF 修复、dirtyAt 冲突）与 2.0.3 `experimental.session_asset` 默认启用（2.6.3 下仍默认关闭，需继续开启）。

### Changed
- `apps/opencode-fnos/app/server/UPSTREAM-INFO.json` 改为 staging 时生成、不再由仓库跟踪；`sign-build/apps/` 签名输入缓存废弃；`sign.sh` 默认一次签 x86 + arm。
- 文档/上架材料更新为 2.1.0 / 2.6.3 / 双架构；ARM64 包待 ARM 真机运行验证。

## [2.0.3] - 2026-12-18

### Fixed
- **会话媒体面板报“无法加载会话媒体 … session_asset 设置”（2.0.2 真机问题）**：上游 OpenCode 2.6.1 的会话资产接口（`GET /api/experimental/session/:id/asset`）受实验开关 `session_asset` 控制，正式版默认关闭并返回 503 `Session assets are off. Turn on the session_asset flag.`；本应用启动上游时的 `OPENCODE_CONFIG_CONTENT` 之前只含 `update:"disable"`。
  - 2.0.3 起默认配置改为 `{"update":"disable","experimental":{"session_asset":true}}`（使用上游支持配置项，不改上游代码/二进制/UI）；
  - 启用后会话资产 API 由 503 → 200；Media 面板可加载会话媒体（如要在时间线直接展示媒体，可在应用内 设置 → 实验 → 时间线中的媒体 开启）；
  - 本地验证：直接上游默认 503 / 开启后 200；经 2.0.3 网关同为 200；子进程环境包含该配置；`verify-fpk.sh`/`sign.sh` 特性检查增加 `session_asset`。
- 同期确认 2.0.2 真机修复：gateway.log 出现 `ui settings saved`（UID 1000，8 键），设置跨访问地址同步已写入 NAS 快照。

## [2.0.2] - 2026-12-18

### Fixed
- **设置跨访问地址不同步（2.0.1 真机问题）**：fnOS 统一网关的 nginx 对 `/app/` 使用 `proxy_set_header Host $host`（去掉端口），`trim_http_cgi` 还可能进一步改写 Host；2.0.1 的同源校验直接比较 `Origin.host` 与 `Host`，导致浏览器保存设置（`PUT /__gateway/ui-settings`）被误判为跨站请求返回 403。设置只留在浏览器本地，不同地址各存各的，且 NAS 快照从未创建（`settings/` 目录不存在、无 `ui settings saved` 日志）。
  - `isSameOriginRequest` 现优先接受浏览器不可伪造的 `Sec-Fetch-Site: same-origin`，或注入脚本附带的 `X-Fnos-Adapter: ui-sync`/`ui-restart` 请求头（跨源需 CORS 预检，而网关不授权），或 `Origin` 与 `Referer` 同源且 `Referer` 位于应用前缀下；跨站/同站异源继续拒绝，并记录 `cross-origin ... rejected` WARN（含 origin/host/site/adapter，便于排障）。
  - 注入脚本保存请求携带 `X-Fnos-Adapter: ui-sync`；`pagehide` 改用 fetch keepalive（不再用无法携带自定义头的 sendBeacon）；恢复页重启按钮携带 `X-Fnos-Adapter: ui-restart`。
  - 快照冲突处理增强：`fnos.ui-sync.meta` 记录 `dirtyAt`；页面加载时若 NAS 快照 `savedAt` 晚于本地 `dirtyAt`，以较新的 NAS 快照为准（修复旧版多个地址遗留 `dirty=true` 互相覆盖旧设置）；本地较新修改仍优先上传。
  - 保存失败时浏览器控制台输出 `[fnos-ui-sync] settings save failed: ...`。
- `sign.sh` / `verify-fpk.sh` 特性检查增加 `x-fnos-adapter`。

## [2.0.1] - 2026-12-18

### Fixed
- **真实 fnOS 统一网关下 2.0.0 显示“无法连接到 OpenCode … 没有响应”**：OpenCode 2.6.1 Rune UI 的同源 API `fetch` 使用 `credentials: "omit"`；fnOS 统一网关凭 NAS 会话 Cookie 注入 `X-Trim-Isadmin/Userid`，无 Cookie 的 API 请求无法通过。
  - 网关注入的适配脚本前置**同源凭据 shim**：包装 `window.fetch`，仅对同源请求强制 `credentials: "same-origin"`（跨源请求保持不变；不读取/转发 Cookie 值）；标记 `window.__FNOS_UI_CREDENTIAL_SHIM__`。
  - 本地用“仅 Cookie 存在时注入 `X-Trim-*`”的模拟 fnOS 网关复现并验证：修复前 API 401、UI 无法连接；修复后 API/WS 带 Cookie → 200，UI 完整加载。
- 同步更新 `sign.sh`/`verify-fpk.sh` 的特性检查（`FNOS_UI_CREDENTIAL_SHIM`）。

### Changed
- 文档/审核材料更新为 2.0.1；未修改上游 OpenCode 源码/二进制/内置 UI。

[2.6.7]: https://github.com/lujih/fnos-opencode/releases/tag/v2.6.7
[2.6.6]: https://github.com/lujih/fnos-opencode/releases/tag/v2.6.6
[2.6.6-2]: https://github.com/lujih/fnos-opencode/releases/tag/v2.6.6-2
[2.6.6-1]: https://github.com/lujih/fnos-opencode/releases/tag/v2.6.6-1
[2.6.5-1]: https://github.com/lujih/fnos-opencode/releases/tag/v2.6.5-1
[2.6.5]: https://github.com/lujih/fnos-opencode/releases/tag/v2.6.5
[2.2.0]: https://github.com/lujih/fnos-opencode/releases/tag/v2.2.0
[2.1.0]: https://github.com/lujih/fnos-opencode/releases/tag/v2.1.0
[2.0.3]: https://github.com/lujih/fnos-opencode/releases/tag/v2.0.3
[2.0.2]: https://github.com/lujih/fnos-opencode/releases/tag/v2.0.2
[2.0.1]: https://github.com/lujih/fnos-opencode/releases/tag/v2.0.1

## [2.0.0] - 2026-12-17

### Changed — 上游同步（OpenCode 2.5.1 → 2.6.1）
- 同步上游 OpenCode **2.6.1**：官方归档 SHA256 `90802c57…`、二进制 SHA256 `25c545e4…`（与 npm 包内二进制一致）；版本号按 major 升至 2.0.0。
- 上游 2.6.1 将 Web UI 改为 **Rune（Rust/Wasm）** 并内置于上游二进制、由 `opencode serve` 直接提供。本项目不再构建/打包静态 UI（移除 `build-ui.sh`/`fetch-upstream-source.sh`/`write-build-info.sh`）；FPK 由 ~177 MiB 降至 **~124.5 MiB**。
- 网关改为**统一反代上游 UI 与 API**：`/`、`boot.js`、`app.js`、`app_bg.wasm`、`snippets/*`、`sw.js`、`/api/*`、WS/SSE 均按 `/app/opencode-fnos` 前缀转发；无尾斜杠挂载 `GET /app/opencode-fnos` 返回 308 到 `/app/opencode-fnos/`（相对 URL 正确解析）。
- 静态资源透传浏览器 `Accept-Encoding`（Wasm/JS 压缩传输）；HTML 与 API 强制 identity（HTML 可注入、SSE 稳定）；HTML 响应注入同步脚本并重算 `content-length`、移除 ETag；上游 `sw.js` 真实透传（不再 no-op）。

### Changed — 设置同步适配 2.6.1
- 引导脚本仍由网关注入，但注入点兼容上游新 HTML（无显式 `<head>` 时插入 `<html …>` 之后，先于 `boot.js` 执行）。
- 同步范围更新：`opencode.global.dat:*` 全局 UI 偏好（`settings.v3`、`rune.settings`、`layout`、`theme`、`language` 等）+ `opencode-color-scheme` + 旧裸 `settings.v*`（2.5.1 迁移兼容）；排除 `server`、`home.servers`、`prompt-history.v1`、`tips.queue`、`plugin.*`、`command.catalog.*`、`rune.launch.*`，以及 `opencode.settings:*`、`opencode.window.*`、`opencode.tabs.live.*`、IndexedDB 草稿。
- 验证：`opencode.global.dat:theme=dark` 在 `127.0.0.1` 写入 → `localhost` 首帧恢复并 `data-scheme=dark`；清空 localStorage 重载恢复；仅含裸 `settings.v3` 的 2.5.1 快照加载后上游生成 `opencode.global.dat:settings.v3` 并被同步回写。

### Changed — 构建/发布/文档
- 移除 Bun/UI 构建依赖；`fetch-upstream.sh` 仍按官方 `SHA256SUMS` 校验归档；`verify-upstream-integrity.sh` 增加归档哈希字段、`ui.mode=upstream-bundled`、无 `server/ui` 检查；`verify-fpk.sh` 校验包内二进制 SHA256、`UPSTREAM-INFO.json`、无 `server/ui`、网关注入特性。
- CI/Release 工作流移除 UI 构建步骤；GitHub Release 只上传一个 `SHA256SUMS.txt`。
- 更新 README/架构图/状态/安全/隐私/设置同步/开发/发布/上架材料；新增 JSPI 浏览器要求说明。

### Breaking / Requirements
- **浏览器要求**：上游 Rune Web UI 需要 WebAssembly JSPI：Chrome/Edge 137+、Firefox 153+、Safari 27+（iPhone/iPad 需 iOS 27+）。旧浏览器将显示上游升级提示页。
- 窗口/标签页/侧栏/最近路由（`opencode.window.browser.<hash>.dat`、`tabs.live`）按服务器 origin 哈希隔离，不跨地址迁移（上游行为）；全局设置/主题/布局/模型/权限偏好会同步。
- 2.6.1 起包内无 `server/ui`；旧 `--base` UI 构建例外移除，仅保留“禁用自更新”与“HTML 响应注入设置同步脚本”两个例外。

## [1.0.20] - 2026-12-15

### Fixed
- 修复升级向导提示占位符未解析（显示 `${upgrade.portAutoTip}` 字面量）：补齐 `[upgrade] portAutoTip`（中/英文）。
- 构建/签名新增 i18n 占位符校验（`scripts/dev-check.sh`），防止回归。

### Added
- 开源仓库整理：GitHub Actions CI/Release、Issue/PR 模板、贡献/安全/支持文档、CHANGELOG、第三方许可与通知。

## [1.0.19] - 2026-12-15

### Added
- **界面设置自动同步**：网关在页面启动前恢复 NAS 快照（`PKGVAR/settings/ui-<uid>.json`），运行时自动保存；换网络/地址、清缓存、换设备后自动恢复。
  - 同步 `settings.v*` 与非敏感 `opencode.global.dat:*`；排除 `server`/`workspace`/`draft` 等；
  - 服务端合并写入、空本地状态不覆盖 NAS 快照、离线 `dirty` 优先；管理员 + 同源写入；
  - 保留手动导出/导入页（`/__gateway/settings-backup`）。
- 设置同步桥仅通过网关响应注入脚本实现，上游源码/二进制/UI 文件未修改。

## [1.0.18] - 2026-12-15

### Fixed
- 移除向导端口项：端口自动管理（默认 4096，占用自动切换），并在安装/配置/升级/重装时保留已有端口，避免升级时被默认值覆盖。
- 新增“设置导出/导入”页，便于手动备份/跨地址迁移界面设置。

## [1.0.17] - 2026-12-13

### Changed
- 适配层审查优化：`/__gateway/health` 公开（管理接口仍需管理员）、重启/设置写接口同源校验、5MB 日志轮转、上游子进程环境脱敏、优雅关闭、诊断增强、启动就绪 60s、端口合法性校验、按 PGID 安全停止。
- 构建/签名增加上游一致性门禁：二进制 SHA256、UI index 哈希、无注入标记；包内写入 `server/UPSTREAM-INFO.json`。

## [1.0.16] - 2026-12-12

### Added
- 本机运行时自适应：若安装了 Git / Python 3.14 应用则优先使用，否则回退系统命令；不声明强依赖。

## [1.0.15] - 2026-12-12

### Fixed
- 修复中文/非 ASCII 文件名读取返回 500（网关转发前按路径段 percent-encode，HTTP/WebSocket 均修复）。

## [1.0.14] - 2026-12-12

### Fixed
- 修复应用中心“异常退出”误报：`status` 改为进程/socket 判定，不再依赖上游 HTTP 就绪状态。

## [1.0.13] - 2026-12-12

### Changed
- 移除 fnOS 向导/应用设置中的模型配置（Provider/API Key/baseURL/模型）；模型与 Provider 全部在应用内 OpenCode 原生设置中配置。

## [1.0.12] - 2026-12-12

### Changed
- 移除自定义“受限模式/标准模式”，权限完全回归 OpenCode 原生 allow/ask/deny 与界面确认；仅保留打包所需的自动更新禁用。

## [1.0.11] - 2026-12-12

### Changed
- 应用图标更新为 OpenCode 窗口 + fnOS 牛角融合的社区设计。

## [1.0.10] - 2026-12-12

### Fixed
- 修复设置保存后 fnOS 自动重启与 `config_callback` 自行重启竞争导致设置显示回默认的问题（移除 `config_callback` 重启）。

## [1.0.0] - 2026-12-11

### Added
- 首个正式版本：fnOS FPK（x86、非 root、统一网关、仅管理员）、OpenCode 2.5.1 原生能力、授权目录/私有工作区、隐私/安全/审核材料；通过 fnOS 开发者中心审核。

[2.0.0]: https://github.com/lujih/fnos-opencode/releases/tag/v2.0.0
[1.0.20]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.20
[1.0.19]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.19
[1.0.18]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.18
[1.0.17]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.17
[1.0.16]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.16
[1.0.15]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.15
[1.0.14]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.14
[1.0.13]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.13
[1.0.12]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.12
[1.0.11]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.11
[1.0.10]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.10
[1.0.0]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.0
