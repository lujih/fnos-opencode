# 项目状态（v2.1.0 / OpenCode 2.6.3，2026-12-18）

## 1. 当前版本与产物

| 项 | 值 |
| --- | --- |
| FPK 版本 | **2.1.0**（同步 OpenCode 2.6.3 + x86/ARM64 双架构 + Web UI 崩溃修复；保留 2.0.x 连接/设置同步/会话媒体修复） |
| 上游基线 | OpenCode **2.6.3**（[v2.6.3](https://github.com/anomalyco/opencode/releases/tag/v2.6.3)，2026-12-17T20:43:56Z） |
| 上游 x86 | `opencode-linux-x64.tar.gz`（128,478,193 B，SHA256 `26959fd6…`）；二进制 269,670,576 B，SHA256 `ad17f7241abb4b8d564e5fd8e494568262d9dc4690054047b572019dae4f302d`，v2.6.3 |
| 上游 arm64 | `opencode-linux-arm64.tar.gz`（126,316,879 B，SHA256 `f540910c…`）；二进制 263,179,256 B，SHA256 `66fcf3d8a575e3c49bffe409dfc6b4df77b258897ab3a1083680da54e316bc95`，ELF AArch64 |
| 官方校验 | 两份缓存归档均与官方 Release `SHA256SUMS` 一致；x86 二进制运行 `opencode --version` = `opencode v2.6.3`；arm64 在 x86 主机用哈希 + ELF AArch64 校验（未执行） |
| 平台 | **x86** 与 **arm**（`os_min_version=1.2.1202`，依赖 `nodejs_v24`；分架构独立 FPK） |
| 当前 unsigned | `dist/opencode-fnos-x86-v2.1.0-oc-2.6.3-unsigned.fpk`：**130,752,692 B**，SHA256 `807f68d3670c6975988ee35ffc9de6e1328db88752732134858bb4ff82bed1e6`<br>`dist/opencode-fnos-arm-v2.1.0-oc-2.6.3-unsigned.fpk`：**129,916,388 B**，SHA256 `cd90c679de7cd8e2a6e136c866c5efb7963d3fb08f452c86cad1e4717866e0cf` |
| 最新 signed | 待维护者 Root 执行 `sign-build/sign.sh` 生成两个架构的 signed 包 |
| 包结构 | `server/opencode`（2.6.3，对应架构）+ `server/gateway-proxy.mjs` + `server/UPSTREAM-INFO.json` + `server/BASELINE`；无 `server/ui`；包内 manifest `platform=x86` 或 `platform=arm` |
| 已安装（本机） | 真机 x86 当前 **2.0.3 / OpenCode 2.6.1**（14:01 升级）；会话媒体已可加载；16:59 出现 Web UI panic（见 §2）；需升级 **2.1.0**；ARM 包待 ARM 设备验证 |

## 2. 真机问题：Web UI 运行时 panic（2.1.0 / OpenCode 2.6.3 修复）

**现象（2.0.3 / OpenCode 2.6.1，16:59，FN Connect HTTPS）**：
> OpenCode ran into a problem / Reload this tab to continue.
> `range end index 317 out of range for slice of length 316`

**定位**：这是上游 **Rune Web UI 运行时（Rust/Wasm）越界 panic**，由 UI 错误边界捕获；不是网关/网络/数据问题（gateway/opencode 进程正常、日志无错误）。上游同类问题 #72121（`range start index 1381 out of range for slice of length 1372`，创建子代理时 Firefox 崩溃）由 Rune Pin 更新 **#72160**（`fix(rune-runtime): isolate PaintKeep and CyclePaint across isolated paint walks`）修复；**OpenCode 2.6.3** 发布说明包含 “Web UI auth and crash fixes”（#72160、#72165 启动 Wasm 预热保护、#72181 原生同源凭据）。用户截图 panic 属同一 `range … index … out of range for slice of length …` 家族，升级 2.6.3 为上游修复路径。
- 2.1.0 同时移除了适配层 `window.fetch` 凭据 shim（2.6.3 已原生支持同源凭据 #72149），进一步减少对 UI 运行时环境的干预。
- 我们无法在本机复现用户的具体会话/浏览器触发条件（无法访问其浏览器会话）；修复依据为上游 release notes / issue #72121 / PR #72160。若 2.1.0 升级后仍复现，请提供浏览器 console 日志与可复现步骤，再评估是否还有上游未覆盖路径。

## 3. 2.1.0 主要变更

### 3.1 同步 OpenCode 2.6.3
- 上游基线更新为 2.6.3，`docs/upstream-baseline.json` 改为分架构（x86/arm）记录归档/二进制 SHA256、大小与版本；
- 缓存归档 `.cache/opencode-linux-x64.tar.gz` 与 `.cache/opencode-linux-arm64.tar.gz` 与官方 `SHA256SUMS` 一致，`fetch-upstream.sh 2.6.3 all` 已校验并写入 `app/server/opencode`、`opencode-arm` 与 `BASELINE=2.6.3`；
- 2.6.3 上游原生以 `credentials: same-origin` 发送 Web UI 请求（#72149），fnOS 会话 Cookie 网关直接可用；**2.1.0 移除 2.0.1 的 fetch 凭据 shim**（不再包装 `window.fetch`，无 `window.__FNOS_UI_CREDENTIAL_SHIM__`）；
- 2.6.3 的 Rune 运行时崩溃修复与 Wasm 预热保护见 §2；
- 2.6.3 仍默认关闭 `session_asset`：启动配置继续使用 `OPENCODE_CONFIG_CONTENT={"update":"disable","experimental":{"session_asset":true}}`；2.6.3 下会话资产接口默认 503 → 启用后 200（已复测）。

### 3.2 x86 + ARM64 分架构打包
- `scripts/fetch-upstream.sh <version> [all|x86|arm]`：按 baseline 校验归档/二进制，支持 `.cache` 归档；x86 写入 `app/server/opencode`，arm 写入 `app/server/opencode-arm`；
- 新增 `scripts/stage-app.sh <x86|arm> <dest>`：为架构临时 staging，设置 manifest `platform`（x86/arm）、放入对应二进制与网关、生成架构化 `UPSTREAM-INFO.json`、校验上游一致性；仓库不再跟踪 `UPSTREAM-INFO.json`；
- `scripts/build-fpk.sh [--arch x86|arm|all]`（默认 all）：分架构构建 unsigned FPK；`verify-fpk.sh` 按 manifest `platform` 校验对应架构基线与包内容；
- `sign-build/sign.sh [key] [all|x86|arm] [cert]`：默认一次签 x86 与 arm 两个包；通过 staging 生成输入，不再使用 legacy `sign-build/apps`；
- `scripts/clean.sh` 支持双架构保留/清理；CI/Release workflow 改为拉取/构建/签名/发布两个架构包与单一 `SHA256SUMS.txt`；
- 保留/回归：设置跨地址同步（Host 改写 CSRF 修复、dirtyAt 冲突）、`session_asset` 媒体、无静态 UI、上游一致性门禁。

## 4. 本轮验证（2.1.0）

- 官方归档 SHA256 与 `SHA256SUMS`：x86/arm64 均一致；x86 二进制 `opencode --version` = 2.6.3；arm64 ELF AArch64；
- `dev-check`、`verify-upstream-integrity.sh`（x86/arm）、`stage-app.sh`（x86/arm）、`build-fpk.sh --arch all`、`verify-fpk.sh`（两个包）通过；
- 2.6.3 + 新网关（无凭据 shim）经**模拟 fnOS 网关**（仅带 Cookie 时注入 `X-Trim-*`；Host 去端口）+ Chromium 160：
  - 新 UI（Home 界面）完整加载；99 个请求全部 `cookie=true`、0 失败、无 console 异常；`window.__FNOS_UI_CREDENTIAL_SHIM__` 为 undefined（shim 已移除）；
  - 两个 origin（127.0.0.1 / localhost）设置同步：A 切换设置后 PUT 200、`ui settings saved`（3 键/2311 B），B 打开 `applied=true`，`settings.v3`/`rune.settings` 完全一致；gateway 日志无错误；
  - 会话媒体：经网关创建会话后 `GET /api/experimental/session/<id>/asset` → 200（`session_asset` 已启用）；
- 上游 2.6.3 默认配置下同接口为 503（确认仍需保留该配置开关）；
- 待验证：x86 真机 2.1.0 升级后长时间/子代理场景不再 panic；ARM 真机安装/运行；2.1.0 签名与商店上传。

## 5. 已知限制 / 风险

- **浏览器要求**：上游 Rune Web UI 需要 Wasm JSPI：Chrome/Edge 137+、Firefox 153+、Safari 27+（iPhone/iPad 需 iOS 27+）；
- **ARM64 运行未验证**：arm 包在 x86 构建机仅完成归档/二进制 SHA256、ELF 架构与 FPK 完整性校验，**需在 ARM fnOS 设备上安装并验证**（界面、API、媒体、设置同步）；
- Web UI panic 修复依赖上游 2.6.3；我们未能复现用户具体触发条件；如仍出现请保留截图/console 反馈；
- 2.6.3 上游行为变化（Home 布局/设置入口等）以官方为准；设置同步脚本在 2.6.3 上验证正常；
- 默认启用上游实验性 `session_asset`（会话媒体索引）；
- 设置跨地址同步首次迁移仍需“先原地址打开 2–3 秒，再换地址”（旧 dirty 状态）；
- 窗口/标签页/侧栏/路由状态不跨 origin 同步；IndexedDB 草稿不同步；
- 2.0.3 及更早的已发布包存在已知问题，请使用 2.1.0。

## 6. 待办（按顺序）

1. Root 运行 `sign-build/sign.sh` 生成 **x86 与 arm 的 v2.1.0 signed 包**（自动 `verify-fpk.sh`）；
2. x86 真机升级 **2.1.0**（保留数据）：验证界面正常、长时间/子代理/媒体面板无 panic、设置跨地址同步、会话媒体；确认此前 2.0.3 的 `session_asset` 报错消失；
3. ARM 真机安装 **arm 包**：验证安装、启动、UI、API/WS、会话媒体、设置同步；
4. 开发者中心上传 x86/arm v2.1.0 签名包 → 解析 → 提交审核（[STORE-SUBMISSION.md](STORE-SUBMISSION.md)，486 字说明）；
5. 推送代码与 `v2.1.0` GitHub Release（x86+arm 资源，旧版本标注 superseded）；
6. 上线后补充真机（x86 + ARM）验证记录。

> 历史：v1.0.20 及更早见 git 历史；2.0.0（同源凭据）→ 2.0.1（连接修复，设置保存被误拒）→ 2.0.2（设置同步修复）→ 2.0.3（会话媒体 `session_asset`）→ **2.1.0（OpenCode 2.6.3 + ARM64 + Web UI 崩溃修复）**。
