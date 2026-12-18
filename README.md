<h1 align="center">Fncode for OpenCode</h1>

<p align="center">
  <img src="docs/public/images/readme-banner.png" alt="Fncode for OpenCode">
</p>

<p align="center">
  <a href="https://github.com/lujih/fnos-opencode"><img src="https://img.shields.io/badge/GitHub-lujih%2Ffnos--opencode-181717?logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://github.com/lujih/fnos-opencode/stargazers"><img src="https://img.shields.io/github/stars/lujih/fnos-opencode?style=flat-square" alt="GitHub stars"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/lujih/fnos-opencode?style=flat-square" alt="License"></a>
  <a href="https://github.com/lujih/fnos-opencode/releases"><img src="https://img.shields.io/github/v/release/lujih/fnos-opencode?style=flat-square" alt="Release"></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/fnOS-Native-1677FF" alt="fnOS Native">
  <img src="https://img.shields.io/badge/OpenCode-2.6.1-000000" alt="OpenCode 2.6.1">
  <img src="https://img.shields.io/badge/FPK-2.0.3-2F6FED" alt="FPK 2.0.3">
  <img src="https://img.shields.io/badge/Node.js-24%2B-339933?logo=node.js&logoColor=white" alt="Node.js 24+">
  <img src="https://img.shields.io/badge/Platform-x86-555555" alt="x86">
</p>

<p align="center">将原生 <a href="https://github.com/anomalyco/opencode">OpenCode</a> 打包为飞牛 fnOS 原生应用（FPK）——通过统一网关在 NAS 上运行 AI 编码代理。</p>

> **非官方社区项目**：本项目与 Anomaly 无隶属或背书关系；OpenCode 商标归 Anomaly 所有。应用免费、不含模型服务，需自备模型 API Key，模型费用由你选择的服务商收取。

---

## 项目简介

**Fncode for OpenCode** 把 OpenCode 官方 Linux 发行版以 **fnOS Native 应用** 形态运行在飞牛 NAS 上：

- OpenCode 以 `opencode serve` 后台运行，仅监听 `127.0.0.1`，由 fnOS 统一网关 `/app/opencode-fnos` 暴露 Web UI 与 API；
- **自 OpenCode 2.6.1 起，上游 Web UI（Rune，Wasm）内置于上游二进制并由 `opencode serve` 直接提供**；本项目网关按前缀反代 UI 与 API，**不再构建/打包静态 UI**，包体显著缩小，也进一步贴近上游原样；
- **不动上游一行代码**：上游源码、二进制、数据库、UI 文件保持原样；只做 fnOS 生命周期、统一网关与设置同步适配（见 [上游一致性](docs/UPSTREAM-INTEGRITY.md)）；
- 权限与模型/Provider 配置全部使用 **OpenCode 原生能力**；文件访问受 fnOS「授权目录」+ ACL 约束；
- 界面设置自动同步到 NAS：换网络/地址、清浏览器缓存、换设备后自动恢复（兼容 2.5.1 → 2.6.x 的旧设置迁移）。

> ⚠️ **浏览器要求（上游 Rune Web UI）**：OpenCode 2.6.1 的 Web UI 需要 WebAssembly JSPI。
> 请使用 **Chrome/Edge 137+、Firefox 153+、Safari 27+**（iPhone/iPad 需 iOS 27+ 的同版本浏览器）。
> 较旧的浏览器（部分手机内置浏览器）会显示「Update your browser」错误页而无法加载；这是上游要求，不是本项目可以绕过的。

## 核心能力

| 能力 | 说明 |
| --- | --- |
| fnOS Native 应用 | FPK 安装/升级/卸载、`run-as: package`（非 root）、统一网关入口、应用中心生命周期 |
| 完整上游 OpenCode Web UI | 2.6.1 起由上游二进制内置提供（Rune Web）；网关反代 `/app/opencode-fnos`（含 Wasm、snippets、字体、Service Worker、API、SSE/WS），不产生静态 UI 构建产物 |
| 原生权限模型 | OpenCode 原生 `allow/ask/deny` 与界面确认；应用不注入自定义权限规则 |
| 模型/Provider 原生配置 | 在应用内 OpenCode 设置中配置 Provider/API Key/baseURL，支持多模型；凭据由 OpenCode 原生存储（`PKGVAR`，0600） |
| 私有工作区 + 授权目录 | 默认私有 `workspace/default-project`；`/vol1` 文件需在应用设置授权具体目录（fnOS ACL） |
| 会话媒体（2.0.3 修复） | 上游 2.6.1 的会话资产索引 `experimental.session_asset` 默认关闭，媒体面板请求会话资产时返回 503；2.0.3 启动 OpenCode 时通过上游支持的 `OPENCODE_CONFIG_CONTENT` 默认启用该实验开关，修复“无法加载会话媒体，请检查连接和服务器的 session_asset 设置” |
| 设置自动同步（v2.0.2 修复跨地址保存） | 网关在代理 HTML 响应中注入适配脚本：启动前从 NAS 恢复 `opencode.global.dat:*` 等 UI 偏好，改动自动回写；兼容旧 `settings.v3` 迁移；排除 `server`/历史/窗口/草稿等敏感或易变项 |
| 设置跨地址保存修复（2.0.2） | fnOS 网关会改写 Host（端口被去掉），2.0.1 的同源校验误把正常保存当作跨站请求拒绝（403），导致设置只留在浏览器本地、两个访问地址各存各的。2.0.2 通过 `Sec-Fetch-Site: same-origin` / 适配器请求头 / Referer 校验正常写入；并让 NAS 较新快照覆盖遗留的本地 dirty 标记 |
| 同源凭据适配（2.0.1 修复） | 上游 2.6.1 Rune UI 的同源 API `fetch` 默认 `credentials: "omit"`，而 fnOS 统一网关依赖 NAS 会话 Cookie 注入 `X-Trim-*`；注入适配脚本仅对**同源**请求强制 `credentials: "same-origin"`（跨源不变），修复 2.0.0 在真实 fnOS 下“无法连接到 OpenCode”的 API 401/403 问题 |
| 统一网关与安全加固 | 仅管理员入口、Basic 注入、CSRF/同源校验、前缀校验、路径规范化 + percent-encode、日志轮转、子进程环境脱敏、优雅关闭 |
| 上游一致性门禁 | 二进制 SHA256（官方归档与 npm 一致）、版本、归档校验和、无 patch/上游源码副本；包内 `UPSTREAM-INFO.json`；`dev-check` + `verify-*` |
| 本机运行时自适应 | 若本机安装了 Git / Python 3.14 应用则优先使用，否则回退系统命令；不声明强依赖 |
| 可恢复 | 残留子进程清理、端口自动切换并持久化（升级/重装保留）、升级前备份 SQLite、恢复页、健康检查 |

## 架构总览

![系统架构](docs/diagrams/system-architecture.png)

```text
浏览器（任意网络/地址）
  → fnOS 统一网关 /app/opencode-fnos → target/app.sock
  → gateway-proxy.mjs（Node 24）
      ├─ 反代上游 Rune Web UI（boot.js、app.js、app_bg.wasm、snippets、sw.js、icons…）
      ├─ 反代 /api /auth /openapi.json HTTP/WS/SSE + Basic 注入
      ├─ 管理员校验 / CSRF / 健康检查 / 诊断 / 无尾斜杠 308 重定向
      ├─ 同源凭据 shim：同源 fetch 强制 same-origin 凭据（fnOS 会话 Cookie 生效）
      └─ 设置同步桥：HTML 响应注入适配脚本 + NAS 快照（PKGVAR/settings/ui-<uid>.json）
  → opencode serve（上游 OpenCode 2.6.1 单文件二进制，仅 127.0.0.1:PORT）
      ├─ 内置 Rune Web UI（上游原样提供）
      └─ SQLite / 私有 workspace（TRIM_PKGVAR）/ fnOS 授权目录
```

**设置同步桥**（不改上游文件，兼容 2.6.x）：

```text
浏览器启动 → 网关返回的 HTML 先执行同源引导脚本
  → 读取 NAS 快照（按 X-Trim-Userid）写入 localStorage
  → boot.js 读取主题/布局/设置 → 首帧即恢复
运行中 → 轮询 localStorage（settings.v*、opencode.global.dat:* 等）
  → 自动 PUT 回 NAS（管理员 + Sec-Fetch-Site/适配器头/Referer 同源校验 + 合并写入；空状态防误清）
```

更多图与说明：[ARCHITECTURE.md](docs/ARCHITECTURE.md) · [SETTINGS-PERSISTENCE.md](docs/SETTINGS-PERSISTENCE.md)

## 当前版本

| 项 | 值 |
| --- | --- |
| FPK 版本 | **2.0.3**（2.0.2 设置同步 + 2.0.3 会话媒体 `session_asset` 默认启用） |
| 上游基线 | OpenCode **2.6.1**（二进制 SHA256 `25c545e46011ddbed9db0bd66c6fd5da406548572e51c74e4b918ed1f02761e6`；官方归档 SHA256 `90802c57ae6c1aab322744314812c9ca4c9aee5ea994d3f79d55d48036e5ea02`） |
| 平台 | x86（`os_min_version=1.2.1202`） |
| 依赖 | `nodejs_v24`（网关）；git/python 为可选自适应，不声明依赖 |
| 浏览器 | 上游 Rune Web UI 要求 JSPI：Chrome/Edge 137+、Firefox 153+、Safari 27+（iOS 27+） |
| GitHub Release | `v2.0.3`：signed 包（如配置签名 secrets）或 unsigned 包 + `SHA256SUMS.txt` |
| fnOS 应用中心 | 1.0.0 已通过审核；真机先后暴露 2.0.0 同源凭据、2.0.1 设置保存被误拒、2.0.2 会话媒体 `session_asset` 未开启问题；**2.0.3 修复并作为本次提交**；材料见 [STORE-SUBMISSION.md](docs/STORE-SUBMISSION.md) |

> 签名包仅由维护者用 fnOS 开发者证书生成；仓库不包含私钥。没有签名 secrets 时 Release 自动回退为 unsigned 包（仅用于开发/测试；上架应用中心需 signed 包）。

## 安装与使用

### 从 fnOS 应用中心

1. 应用中心搜索 **Fncode for OpenCode**（或手动安装 Release 中的签名 FPK）；
2. 从桌面入口打开应用（仅管理员账号可见）；建议使用满足上述 JSPI 要求的现代浏览器；
3. 在应用内 OpenCode 设置（Providers/Auth）中配置模型/API Key；
4. 如需访问 `/vol1` 文件：应用设置 → **授权目录** → 添加具体子目录 → 重启应用；在「打开项目」输入完整路径（工作区 `PROJECT-PATHS.md` 有清单）。

### 从 GitHub Releases 手动安装

- 下载最新 Release 的 `*.fpk`（`signed` 为应用中心包；`unsigned` 仅本地测试）；
- 应用中心 → 手动安装 → 选择 FPK；首次安装请先确认已安装 `nodejs_v24` 运行时；
- **升级提示**：2.6.1 的 Web UI 为全新 Rune 界面（上游提供），旧版 `ui` 静态资源不再打包；升级后首次打开会由上游自动迁移 2.5.1 的界面设置/标签页状态。

> 安全提示：请只安装来自本仓库 Releases 或 fnOS 应用中心的包；不要公开分享你的设置备份（可能含服务器连接信息）。

## 从源码构建

### 环境要求

- Linux x86_64（推荐 fnOS / Debian 系）；`bash`、`curl`、`tar`、`python3`、`openssl`
- Node.js **24+**；`fnpack` **1.3.3**（[fnOS 打包工具](https://static2.fnnas.com/fnpack/fnpack-1.3.3-linux-amd64)）
- 上游基线：OpenCode **2.6.1**（2.6.1 起 Web UI 内置于二进制，无需 Bun/UI 构建）

```bash
# 1) 获取上游二进制（自动校验官方 SHA256SUMS）
./scripts/fetch-upstream.sh 2.6.1 x64-baseline
#   写入 app/server/BASELINE；无需再构建静态 UI

# 2) 静态检查 + 组装 + 上游一致性门禁 + fnpack --nosign
./scripts/dev-check.sh
./scripts/build-fpk.sh

# 3) 校验产物
./scripts/verify-fpk.sh dist/opencode-fnos-x86-v2.0.3-oc-2.6.1-unsigned.fpk
```

**签名**（Root / 持有开发者私钥的维护者）：

```bash
./scripts/build-fpk.sh          # 生成仓库内 app/server/opencode 与 unsigned 包
bash sign-build/sign.sh /path/to/developer.key
# 产出 sign-build/opencode-fnos-x86-v<版本>-oc-2.6.1-signed.fpk
```

> 维护者本地若已有 `sign-build/apps/` 缓存，`build-fpk.sh` 会自动复用二进制（缓存不入 git）。旧版静态 UI 构建脚本已在 2.6.1 适配时移除。
> **2.0.2 → 2.0.3**：仅上游运行时配置增加 `experimental.session_asset:true`（启用上游实验性会话资产索引，修复会话媒体面板）；升级请使用 2.0.3 包，无需改动上游文件。
> **2.0.1 → 2.0.2**：仅网关同源校验/适配脚本变化（修复设置跨地址保存 + 快照冲突处理）；2.0.2 起真机设置跨地址同步已正常。
> **2.0.0 → 2.0.1**：仅网关注入脚本变化（同源凭据 shim）；旧 2.0.0/2.0.1 已有真机问题，直接用 2.0.3。完整开发与发布说明见 [DEVELOPMENT.md](docs/DEVELOPMENT.md) 与 [RELEASING.md](docs/RELEASING.md)。

## 仓库结构

```text
.
├── apps/opencode-fnos/          # FPK 打包输入（manifest/cmd/config/wizard/i18n/app/图标）
├── packages/opencode-gateway/   # 零依赖 Node ESM 网关适配层（上游 UI 反代 + 设置同步桥 + 守护）
├── scripts/                     # 下载、构建、校验、清理、开发自检
├── sign-build/                  # sign.sh、开发者证书（公开）、签名输入缓存、签名包
├── dist/                        # 当前版本 unsigned 包 + SHA256SUMS
├── docs/                        # 架构/状态/安全/隐私/设置同步/验证/上架材料（见下方索引）
├── .github/                     # CI、Release workflow、Issue/PR 模板
├── THIRD-PARTY-LICENSES/        # 上游 OpenCode MIT、Apache-2.0 等许可文本
└── THIRD-PARTY-NOTICES.md       # 第三方组件声明
```

## 文档索引

| 文档 | 内容 |
| --- | --- |
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | 架构、进程、请求链路、生命周期、设置同步桥、发布流水线（含图） |
| [STATUS.md](docs/STATUS.md) | 当前版本、已完成项、已知限制、验证摘要、待办 |
| [UPSTREAM-INTEGRITY.md](docs/UPSTREAM-INTEGRITY.md) | 上游一致性绝对守则、基线证据、两个打包例外、发布门禁 |
| [ADAPTER-BOUNDARY.md](docs/ADAPTER-BOUNDARY.md) | 允许/禁止的适配边界与变更检查清单 |
| [SETTINGS-PERSISTENCE.md](docs/SETTINGS-PERSISTENCE.md) | 设置分层、2.6.x 自动同步范围、排除项、迁移与排障 |
| [USER-GUIDE.md](docs/USER-GUIDE.md) | 安装、模型配置、授权目录、设置同步、浏览器要求、FAQ |
| [DEVELOPMENT.md](docs/DEVELOPMENT.md) | 开发环境、构建流程、本地联调、约定 |
| [RELEASING.md](docs/RELEASING.md) | 版本/标签/GitHub Release/fnOS 应用中心发布流程 |
| [SECURITY.md](docs/SECURITY.md) · [PRIVACY.md](docs/PRIVACY.md) | 安全控制、威胁模型、数据流与本地存储 |
| [AUTHORIZED-DIRECTORIES.md](docs/AUTHORIZED-DIRECTORIES.md) | 私有工作区、授权目录、权限边界与排障 |
| [VALIDATION.md](docs/VALIDATION.md) | 当前验证记录（构建门禁、UI 反代、设置同步、迁移、i18n） |
| [ADAPTER-REVIEW.md](docs/ADAPTER-REVIEW.md) · [ADAPTER-REVIEW-500.md](docs/ADAPTER-REVIEW-500.md) | 适配层审查报告（完整版 / 500 字版） |
| [STORE-SUBMISSION.md](docs/STORE-SUBMISSION.md) | 上架表单、审核说明、截图与规则对照 |
| [NEXT-STEPS.md](docs/NEXT-STEPS.md) | 当前待办与后续路线 |
| [CHANGELOG.md](CHANGELOG.md) | 版本变更记录 |
| [BUGREPORT-FNOS-ACL.md](docs/BUGREPORT-FNOS-ACL.md) | fnOS 卸载后 ACL 残留问题记录（平台侧） |
| [ICON-DESIGN.md](docs/ICON-DESIGN.md) | 图标设计说明 |
| [diagrams/](docs/diagrams/) | Mermaid 源码与 PNG |

## 上游一致性（重要）

**绝对守则：OpenCode 与上游完全一致，不修改任何代码/二进制/数据库/UI 文件。** 自 2.6.1 起仅保留两个打包/适配例外：

1. **上游运行时配置**（通过上游支持的 `OPENCODE_DISABLE_AUTOUPDATE=1` + `OPENCODE_CONFIG_CONTENT`）：`{"update":"disable"}` 禁用自更新，避免包内二进制被替换；`{"experimental":{"session_asset":true}}` 启用上游 2.6.1 实验性会话资产索引（默认关闭；2.0.3 起默认开启，会话媒体面板需要）；均为上游支持的配置项，不改代码/文件；
2. **适配脚本注入**（设置同步 + 同源凭据 shim）：网关在**代理返回的 HTML 响应**中插入同源 `<script src="…/__gateway/ui-settings-bootstrap.js">`；该脚本在页面启动前执行，既负责从 NAS 恢复/回写全局 UI 设置，也把**同源** `fetch` 请求的 `credentials` 强制为 `same-origin`（上游 2.6.1 UI 默认 `omit`，会使 fnOS 统一网关看不到会话）；**跨源请求不改动**，不读取/不转发 Cookie 值。上游源码、二进制、内置 UI 文件在磁盘/包内保持原样。

> 2.6.1 起上游 UI 已内置在二进制中并由 `opencode serve` 直接提供，**不再需要**旧版的 `--base` UI 构建；不再打包 `server/ui` 静态文件，`verify-fpk.sh` 会拒绝包含 `server/ui` 的包。
> 构建/签名会运行 `scripts/dev-check.sh` 与 `scripts/verify-upstream-integrity.sh`；`verify-fpk.sh` 校验包内二进制 SHA256 与 `server/UPSTREAM-INFO.json`。详见 [UPSTREAM-INTEGRITY.md](docs/UPSTREAM-INTEGRITY.md)。

## 参与贡献

欢迎 Issue、PR、文档修正与真机验证反馈：

- 提交前请先读 [CONTRIBUTING.md](CONTRIBUTING.md) 与 [ADAPTER-BOUNDARY.md](docs/ADAPTER-BOUNDARY.md)；
- 运行 `./scripts/dev-check.sh`；涉及构建/发布改动请补充 [VALIDATION.md](docs/VALIDATION.md) 记录；
- 请勿提交私钥、API Key、授权目录中的个人文件；安全问题请走 [SECURITY.md](SECURITY.md) 的私下渠道；
- 社区准则见 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)；问题与支持见 [SUPPORT.md](SUPPORT.md)。

## 已知限制

- 仅 x86；依赖 `nodejs_v24`；
- **浏览器要求**：上游 2.6.1 Rune Web UI 需要 WebAssembly JSPI（Chrome/Edge 137+、Firefox 153+、Safari 27+；iPhone/iPad 需 iOS 27+）；不满足的浏览器将无法加载 UI；
- UI 由上游二进制提供，网关必须同时反代 `/api` 与静态 UI 路径；上游若更改 HTML 注入点/路由约定，需重新验证与适配；
- 设置自动同步覆盖 `opencode.global.dat:*` 等全局 UI 偏好，**不含**按访问源哈希隔离的窗口/标签页状态（`opencode.window.*`、`opencode.tabs.live.*`）、草稿（IndexedDB）、`prompt-history.v1`、`server` 等；这些仍遵循上游的按 origin/设备行为；
- 同源凭据 shim 只影响浏览器对**同一 origin** 的请求（使其带上 fnOS 会话 Cookie）；不会向跨源地址携带 Cookie；
- 2.0.1 同源凭据与 2.0.2 设置保存修复已在真机（2.0.2，gateway.log 出现 `ui settings saved`）与模拟 fnOS 网关（Cookie 门控 + Host 去掉端口）+ Chromium 160 中验证；2.0.3 的 `session_asset` 配置已在本地验证会话资产 API 从 503 → 200；
- 升级 2.0.2 后，**请先在你要保留设置的那个访问地址打开应用并等待 2–3 秒**（让本地设置写入 NAS 快照），再打开另一个地址；旧版遗留的本地 dirty 标记会被较新的 NAS 快照覆盖；
- 2.0.3 起默认启用上游实验性会话资产索引（`experimental.session_asset`），会为会话中出现的图片/视频/音频/文档建立本地索引；如不需要可反馈；
- 授权目录为整目录授权；AI 读取内容会发送给你配置的模型服务商；
- fnOS 卸载后可能残留旧目录 ACL（平台行为，见 [BUGREPORT-FNOS-ACL.md](docs/BUGREPORT-FNOS-ACL.md)）。

## 许可与致谢

- 本项目代码：[MIT](LICENSE)；
- 上游 [OpenCode](https://github.com/anomalyco/opencode)：MIT；本仓库随附 [OpenCode-MIT.txt](THIRD-PARTY-LICENSES/OpenCode-MIT.txt)；
- 网关适配层思路/骨架参考 [FNOSP/fnos-dsh](https://github.com/FNOSP/fnos-dsh) 的 `@tnnevol/fnos-gateway`（Apache-2.0）；本仓库随附 [Apache-2.0.txt](THIRD-PARTY-LICENSES/Apache-2.0.txt)；详细声明见 [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) 与 `apps/opencode-fnos/app/NOTICE`；
- 打包格式与规范遵循飞牛 fnOS 开发者文档；应用图标为 OpenCode 窗口与 fnOS 牛角元素融合的社区设计，非官方 logo。

<p align="center"><sub>Fncode for OpenCode — unofficial community packaging. OpenCode is a trademark of Anomaly.</sub></p>
