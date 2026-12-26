# 项目状态（v2.6.7-2 设置同步修复 / OpenCode 2.6.7，2026-12-26）

## 1. 当前版本与产物

| 项 | 值 |
| --- | --- |
| FPK 版本 | **2.6.7-2**（修复 2.6.7-1 设置跨地址同步回归；上游仍为 OpenCode 2.6.7；详见 [CHANGELOG.md](../CHANGELOG.md)） |
| 开发者 / 发布者 | 开发者（上游）`Anomaly` — https://github.com/anomalyco/opencode；发布者 `Fncode` — https://github.com/lujih/fnos-opencode |
| 上游基线 | OpenCode **2.6.7**（[v2.6.7](https://github.com/anomalyco/opencode/releases/tag/v2.6.7)，2026-12-22T10:06:34Z） |
| 上游 x86 | `opencode-linux-x64.tar.gz`（129,773,307 B，SHA256 `528ca8f3…`）；二进制 271,288,496 B，SHA256 `e92f7128630d206bd32ae5a8e9adfed106b1c97082ffdc591e742ae6a396d34f`，`opencode v2.6.7` |
| 上游 arm64 | `opencode-linux-arm64.tar.gz`（127,608,651 B，SHA256 `0dfa90d9…`）；二进制 264,752,120 B，SHA256 `1eeba81d810fff55f6cfbbacbeb566ee8b39c542b21650137000879294643634`，ELF AArch64 |
| 官方校验 | `.cache/` 两份归档的大小与 SHA256 与 GitHub Release v2.6.7 资产 digest 一致；x86 二进制 `opencode --version` = `opencode v2.6.7`；arm64 在 x86 主机用哈希 + ELF AArch64 校验（未执行） |
| 平台 | **x86** 与 **arm**（`os_min_version=1.2.1202`，依赖 `nodejs_v24`；分架构独立 FPK） |
| 当前 unsigned | `dist/opencode-fnos-x86-v2.6.7-2-oc-2.6.7-unsigned.fpk`：**132,057,765 B**，SHA256 `8db814742f05792b7e5b456330c674d22b88c76e3d13b948289aecd25b7717a8`<br>`dist/opencode-fnos-arm-v2.6.7-2-oc-2.6.7-unsigned.fpk`：**131,228,217 B**，SHA256 `51acaac06698eec7eb79fe6422d359651477fc2df626b1eda81e8e2ded9b1e28` |
| 最新 signed | **2.6.7-2 x86 + arm 已由维护者签发并真机安装验证**（`sign-build/`，不入 git；x86 132,061,342 B `cf47877e…`、arm 131,234,696 B `47fdf2a0…`，均通过 `verify-fpk --require-signature`）；旧版本 signed/unsigned 由构建/签名脚本自动清理，只保留当前版本，不再备份旧版本。 |
| CI 自动打包 | `.github/workflows/ci.yml`：push/PR 自动静态检查 + 构建 x86/arm FPK（有签名 secrets 且为 main push 时签名）并上传 artifact；tag `v2.6.7-2` 已由 `release.yml` 发布 [`v2.6.7-2`](https://github.com/lujih/fnos-opencode/releases/tag/v2.6.7-2) Release（仅 unsigned x86/arm + `SHA256SUMS.txt`，不配置签名 secrets；CI 构建与本地产物哈希不同）。 |
| 包结构 | `server/opencode`（2.6.7，对应架构）+ `server/gateway-proxy.mjs` + `server/UPSTREAM-INFO.json` + `server/BASELINE`；无 `server/ui`；manifest `platform=x86`/`arm` |
| 已安装（本机） | 真机 x86 已安装并运行 **2.6.7-2**（2026-12-26 16:22 上线；已装清单 `version=2.6.7-2`，包内网关哈希与仓库一致；网关与上游均以包用户运行，仅监听 127.0.0.1）；用户真机确认终端/消息、媒体、Service Worker、授权目录、中文文件名、应用中心/向导文案正常；**设置跨地址同步已修复、重启自启动正常**；ARM 包可构建但仍无 ARM 真机验证 |
| 诊断日志 | 默认关闭，仅 `OPENCODE_FNOS_DIAG=1` 时写入 `/tmp/opencode-fnos-request-diag.log`（0644、脱敏、2 MB 轮转） |

## 2. 本轮上游变化（2.6.6-2 → 2.6.7）

- **启动与前端包加载性能**：预加载核心脚本，菜单、面板、对话框、预览、插件、主题、图标与 `Settings` 改为按需加载（#73864 等）。
- **更小的 Web/Desktop 包体**：脚本压缩、`CommitMono` 改用 WOFF2、语言包/主题/图标/声音/插件精简（#73756 等）。
- **插件与远程 GUI**：远程 GUI 插件按来源服务器隔离，限制特权命令与 `Console` 检查/eval/clear 到特权插件；修复插件 `Store` 持久化、fetch 超时与重复 bundle 下载（#73809、#73904 等）。
- **终端与输入法**：窄/矮面板中保持提示符、光标与 IME 文本可见；支持 Kitty 键盘协议的重复/释放事件；失焦时清除按住键；后台 shell 输出在淘汰或重启后保留（#73811、#73956 等）。
- **上游 UI 引擎修复**：文本测量、虚拟列表滚动、截断换行、无障碍快捷键、Windows 启动字体、提示框、框架恢复、GPU/WARP 回退、视频播放、Windows/Android IME、Wayland 剪贴板/快捷键/`$APPIMAGE` 重启，以及 OpenCode Web 的裁剪、触摸拖动与恢复（#73815 等）。
- **浏览器要求不变**：继续沿用 2.6.4 起的标准 async WebAssembly（Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI）。
- **保留**：2.6.3 上游原生同源凭据（#72149）、Rune 运行时越界 panic 修复（#72160/#72165）、旧凭据 shim 移除；网关继续注入 `experimental.session_asset=true`，并保留 2.6.6-2 的 Host 去端口同源判定修复。
- **版本号策略**：纯上游同步使用 `2.6.7`；仅适配层修复才使用 `2.6.7-N`。开发者链接指向上游仓库、发布者链接指向本仓库。

## 3. 本轮验证（2.6.7 / 2.6.7）

- 官方归档/二进制：缓存归档大小与 SHA256 与官方 v2.6.7 资产 digest 一致；x86 二进制版本 v2.6.7；arm64 ELF AArch64；
- `fetch-upstream.sh 2.6.7 all`、`verify-upstream-integrity.sh`（x86/arm）、`dev-check.sh`、`build-fpk.sh --arch all`、`verify-fpk.sh`（两包）通过；产物见 §1；
- 网关 **14 项**集成测试全部通过（管理员门槛、HTML 注入、前缀边界、路径穿越、重复头、Cookie/转发头清洗、跨站 POST/WS 拒绝、无端口 Host 同源判定、同源 WS、设置快照权限、并发设置合并、并发重启）；
- **B0 止损修复（2026-12-23）**：`clean.sh` 默认不再删除任何 signed 包（`--prune-signed` 删除旧 signed；不再归档/备份旧版本）；`verify-fpk.sh` 逐成员校验 `checksums.json`（22/22）并断言 `manifest.checksum == md5(app.tgz)`、证书与 `signature.json` 匹配（RSA 签名由应用中心解析，本地不声称已验证）；`build-fpk.sh`/`sign.sh` 结束自动重写并自检 `SHA256SUMS.txt` 并自动清理旧版本。回归见 [VALIDATION.md](VALIDATION.md) §18.3；
- **B1 产物一致性（2026-12-23）**：unsigned 2.6.7 由 HEAD 重建（后被 B3 的 `2.6.7-1` 取代）；`verify-fpk` 新增包内文件与仓库源码 SHA256 比对（顶层 21 + app.tgz 11）；
- **B2 供应链加固（2026-12-23）**：fnpack SHA256 固定（已与官方下载核对）并在执行前校验；checkout 不持久化凭据、release 权限收敛并加并发、Actions 按 commit SHA 固定；`stage-app` 拒绝危险 DEST；缓存下载成功后才替换；`.gitignore` 补密钥模式并允许跟踪 `dist/README.md`；
- **B4 低风险修复（2026-12-23）**：安装预检同时检查目标卷与数据卷；升级写 settings.env 失败会记录并退出；就绪探测改用 node 读取密码文件（不出现在 argv）；上游版本号精确比较；内嵌组件补齐 MIT 全文；图标嵌入 sRGB。R-26/R-32 后续已于 2026-12-26 真机确认；
- **B5 测试基础设施（2026-12-23）**：新增 `tests/docs/consistency.test.mjs`（版本/哈希/链接/锚点一致性）、`tests/lifecycle/lifecycle.test.sh`（14 项）与 `tests/e2e/ui-settings-sync.mjs`（无头 Chromium 双 origin），均由 `dev-check.sh` 按条件执行；shellcheck 0.12.0 检查 0 warnings；
- **2.6.7-2 设置同步回归修复（2026-12-26）**：用户真机反馈“设置跨地址同步失效”。复现（mock 上游镜像真实 HTML 的 `<meta name="referrer" content="no-referrer">`）确认 2.6.7-1 的 Referer 校验拒绝了所有不带 Referer 的设置写请求（日志 `ui-settings write without app referer rejected {"referer":null,"adapter":"ui-sync"}`）。现改校验注入脚本必带的 `x-fnos-adapter` 头，带 Referer 时仍要求属于本应用；网关测试 21/21、mock/真实上游 e2e 通过；包内代码变化 → 版本 `2.6.7-2`，双架构 unsigned 重建，并已由 Root 签发、真机安装验证（设置同步恢复、重启自启动正常）。
- Chromium 1255（Chrome 159）+ CDP 双 origin（隔离网关 + 2.6.7 x86）：
  - A（`127.0.0.1`）64 个应用请求、B（`localhost`）56 个应用请求，均无 4xx/5xx、0 console 错误；A 仅 1 个主动中止的 `fetch`（`ERR_ABORTED`）；
  - Service Worker 注册、安装并 `activated`，控制两个客户端；
  - 设置跨地址同步：A 写入自定义键与 `settings.v3` → NAS 快照保存；B 打开后 `applied=true`，两个键均恢复；
  - 本地测试网关使用 `GATEWAY_DEV_BYPASS_ADMIN=1`：CDP 额外请求头不作用于 Service Worker 脚本请求，真实 fnOS 前置网关会为所有请求注入身份头。

## 4. 已知限制 / 风险

- **浏览器最低要求**：Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（上游 2.6.4+）；旧浏览器可能提示不支持；不再要求 JSPI；
- **ARM64 运行未验证**：arm 包在 x86 构建机仅完成归档/二进制 SHA256、ELF AArch64 与 FPK 结构校验，需 ARM 设备安装运行验证；
- **真机 x86 已运行 2.6.7-2**（2026-12-26 16:22 安装，经包内哈希核对与仓库一致）；用户确认设置跨地址同步已修复、重启自启动正常，终端/消息、媒体、Service Worker、授权目录、中文文件名、应用中心/向导文案正常；模型对话与浏览器最低版本矩阵未逐项确认；
- **子代理“无法停止”残留状态（上游行为，已于 2026-12-25 修复验证）**：根因是状态持久化与内存执行不一致——`job.status` 与 `session_part` 工具状态是落盘记录，真正的执行回路只在服务进程内存；重启销毁内存但不回写记录，UI 按记录渲染“运行中”（时长按旧时间戳续算），停止按钮只中断内存回路故无效。处置：Root 终端运行 `scripts/fix-stuck-subagents.sh`（先备份整库、停服、再把残留置终态；已带模拟 DB 回归测试）；
- **旧版本保留策略（2026-12-26 起）**：不再备份/归档旧版本；`build-fpk.sh` 自动清理 `dist` 旧 unsigned，`sign.sh` 自动清理 `sign-build` 旧 signed；只保留当前 `2.6.7-2`；GitHub Release 最新为 `v2.6.7-2`（仅 unsigned）；
- **多浏览器未实测**：仅有 Chromium 1255；Chrome/Edge、Firefox、Safari 的最低版本来自上游说明；
- 上游 2.6.7 的侧栏/设置项变化可能带来新的 localStorage 键（`opencode.global.dat:*` 仍在同步白名单范围内）；首次跨地址迁移仍按旧版 dirty 规则，先在原地址打开 2–3 秒再换地址；
- 继续默认启用上游实验性 `session_asset`（会话媒体索引）；
- Service Worker 由上游原生实现，本项目仅反代+注入设置脚本；若上游未来改变 HTML 注入点或存储键需再适配；
- 一包一版：每次上游更新仍需构建/签名/上架；此前评估的启动器方案暂不实施。

## 5. 待办（按顺序）

1. ✅ 2.6.7-2 signed 包已生成并真机验证（x86 `cf47877e…`、arm `47fdf2a0…`）；
2. ✅ x86 真机 2.6.7-2 已安装运行：设置跨地址同步、重启自启动、终端/消息、媒体、Service Worker、授权目录、中文文件名、应用中心/向导文案正常；
3. ⏳ 开发者中心上传 x86 的 v2.6.7-2 签名包 → 解析 → 提交审核（[STORE-SUBMISSION.md](STORE-SUBMISSION.md)）；
4. ⏳ ARM 真机安装 arm 包并复验（无设备前不得提交商店）；
5. ✅ 代码已推送 `main`；`v2.6.7-2` tag 与 GitHub Release 已发布（仅 unsigned x86/arm + SHA256SUMS）；
6. ⏳ 上线后补充真机（x86 + ARM）验证记录。

> 历史：v1.0.20 及更早见 git 历史；2.0.0 → 2.1.0（OpenCode 2.6.3 + x86/ARM64）→ 2.2.0（OpenCode 2.6.5 过渡构建）→ 2.6.5 → 2.6.5-1 → 2.6.6 → 2.6.6-1/-2 → 2.6.7 → 2.6.7-1 → **2.6.7-2（当前）**。
