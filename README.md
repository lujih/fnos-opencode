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
  <img src="https://img.shields.io/badge/OpenCode-2.6.7-000000" alt="OpenCode 2.6.7">
  <img src="https://img.shields.io/badge/FPK-2.6.7--1-2F6FED" alt="FPK 2.6.7-1">
  <img src="https://img.shields.io/badge/Node.js-24%2B-339933?logo=node.js&logoColor=white" alt="Node.js 24+">
  <img src="https://img.shields.io/badge/Platform-x86%20%7C%20ARM64-555555" alt="x86 | ARM64">
</p>

<p align="center">将原生 <a href="https://github.com/anomalyco/opencode">OpenCode</a> 打包为飞牛 fnOS 原生应用（FPK）——通过统一网关在 NAS 上运行 AI 编码代理。</p>

> **非官方社区项目**：本项目与 Anomaly 无隶属或背书关系；OpenCode 商标归 Anomaly 所有。应用免费、不含模型服务，需自备模型 API Key，模型费用由你选择的服务商收取。

---

## 项目简介

**Fncode for OpenCode** 把 OpenCode 官方 Linux 发行版以 **fnOS Native 应用** 形态运行在飞牛 NAS 上：

- OpenCode 以 `opencode serve` 后台运行，仅监听 `127.0.0.1`，由 fnOS 统一网关 `/app/opencode-fnos` 暴露 Web UI 与 API；
- **自 OpenCode 2.6.1 起，上游 Web UI（Rune，Wasm）内置于上游二进制并由 `opencode serve` 直接提供**；本项目网关按前缀反代 UI 与 API，**不再构建/打包静态 UI**，包体显著缩小；
- **应用版本与上游对齐（上游 2.6.7 / 应用 2.6.7-1）**：应用版本以 2.6.7 为上游基线；纯上游同步用 `X.Y.Z`，仅适配层修复才加 `-N` 后缀。开发者（上游）为 [anomalyco/opencode](https://github.com/anomalyco/opencode)，发布者为本仓库 [lujih/fnos-opencode](https://github.com/lujih/fnos-opencode)。
- **同步上游 OpenCode 2.6.7**：2.6.4 起 Web UI 支持标准 async WebAssembly，浏览器最低要求为 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（不再要求 JSPI）。2.6.7 带来启动与前端包加载性能优化（预加载核心脚本、按需加载菜单/面板/对话框/设置）、更小的 Web/Desktop 包体（压缩脚本、WOFF2 字体、精简语言包与主题）、插件与终端修复，以及上游 UI 引擎修复。2.6.3 起的上游原生同源凭据（#72149）、Rune 运行时越界崩溃修复（#72160/#72165）继续保留，旧凭据 shim 已移除；
- **x86 与 ARM64 双架构**：同一套源码按架构分别打包（`platform=x86` / `platform=arm`），各自只携带对应上游二进制；
- **不动上游一行代码**：上游源码、二进制、数据库、UI 文件保持原样；只做 fnOS 生命周期、统一网关、设置同步与运行时配置适配（见 [上游一致性](docs/UPSTREAM-INTEGRITY.md)）；
- 权限与模型/Provider 配置全部使用 **OpenCode 原生能力**；文件访问受 fnOS「授权目录」+ ACL 约束；
- 界面设置自动同步到 NAS：换网络/地址、清浏览器缓存、换设备后自动恢复（兼容 2.5.1 → 2.6.x 的旧设置迁移）。

> **浏览器要求（上游 Rune Web UI）**：OpenCode 2.6.4 起 Web UI 使用标准 async WebAssembly，**不再要求 WebAssembly JSPI**；最低版本为 **Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iPhone/iPad 需 iOS 17.4+）**。低于该版本的浏览器可能显示上游的“不支持的浏览器”提示；这是上游要求，不是本项目可以绕过的。

## 核心能力

| 能力 | 说明 |
| --- | --- |
| fnOS Native 应用 | FPK 安装/升级/卸载、`run-as: package`（非 root）、统一网关入口、应用中心生命周期 |
| 完整上游 OpenCode Web UI | 2.6.7 由上游二进制内置提供（Rune Web）；网关反代 `/app/opencode-fnos`（含 Wasm、snippets、字体、Service Worker、API、SSE/WS），不产生静态 UI 构建产物 |
| 原生权限模型 | OpenCode 原生 `allow/ask/deny` 与界面确认；应用不注入自定义权限规则 |
| 模型/Provider 原生配置 | 在应用内 OpenCode 设置中配置 Provider/API Key/baseURL，支持多模型；凭据由 OpenCode 原生存储（`PKGVAR`，0600） |
| 私有工作区 + 授权目录 | 默认私有 `workspace/default-project`；`/vol1` 文件需在应用设置授权具体目录（fnOS ACL） |
| 浏览器兼容扩展（2.6.4） | 上游 2.6.4 起不再要求 JSPI/Chrome 137+；支持 Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iOS 17.4+）；修复同源反向代理/SSO 会话过期后卡在连接服务器；Web 粘贴不再依赖 clipboard-read |
| x86 + ARM64 双架构（2.1.0） | 同一源码按架构分别打包：x86 使用 `opencode-linux-x64.tar.gz`，arm 使用 `opencode-linux-arm64.tar.gz`；产物分别命名 `opencode-fnos-x86-*` / `opencode-fnos-arm-*`，各自只含一个架构的上游二进制 |
| Web UI 崩溃修复（2.1.0） | 同步 OpenCode 2.6.3：修复 Rune 运行时在绘制/子代理场景的越界 panic（与 `range end index … out of range for slice of length …` 同类，上游 #72121/#72160）及启动 Wasm 预热崩溃保护（#72165） |
| 上游原生同源凭据（2.6.3） | OpenCode 2.6.3 起 Rune Web UI 原生以 `credentials: same-origin` 发送 API/SSE/WS 请求（上游 #72149），适配 fnOS 会话 Cookie 反向代理；2.1.0 已移除 2.0.1 的临时 fetch shim |
| 会话媒体（2.0.3 起） | 通过上游支持的 `OPENCODE_CONFIG_CONTENT` 默认启用 `experimental.session_asset`（上游 2.6.x 默认关闭），使会话媒体面板可加载图片/视频/音频/文档；时间线媒体显示可在 设置 → 实验 中开启 |
| 设置自动同步（v2.0.2 修复跨地址保存） | 网关在代理 HTML 响应中注入适配脚本：启动前从 NAS 恢复 `opencode.global.dat:*` 等 UI 偏好，改动自动回写；兼容旧 `settings.v3` 迁移；排除 `server`/历史/窗口/草稿等敏感或易变项 |
| 设置跨地址保存修复（2.0.2） | fnOS 网关会改写 Host（端口被去掉）；2.0.2 起通过 `Sec-Fetch-Site: same-origin` / 适配器请求头 / Origin-Referer 校验正常写入，并让 NAS 较新快照覆盖遗留本地 dirty 标记 |
| 统一网关与安全加固 | 仅管理员入口、Basic 注入、CSRF/同源校验、前缀校验、路径规范化 + percent-encode、日志轮转、子进程环境脱敏、优雅关闭 |
| 上游一致性门禁 | 分架构二进制 SHA256、版本、归档校验和、无 patch/上游源码副本；包内 `UPSTREAM-INFO.json`；`dev-check` + `verify-*` |
| 本机运行时自适应 | 若本机安装了 Git / Python 3.14 应用则优先使用，否则回退系统命令；不声明强依赖 |
| 可恢复 | 残留子进程清理、端口自动切换并持久化（升级/重装保留）、升级前备份 SQLite、恢复页、健康检查 |

## 架构总览

![系统架构](docs/diagrams/system-architecture.png)

```text
浏览器（任意网络/地址；Chrome/Edge 114+、Firefox 112+、Safari 17.4+）
  → fnOS 统一网关 /app/opencode-fnos → target/app.sock
  → gateway-proxy.mjs（Node 24；同一适配层，x86/arm 通用）
      ├─ 反代上游 Rune Web UI（boot.js、app.js、app_bg.wasm、snippets、sw.js、icons…）
      ├─ 反代 /api /auth /openapi.json HTTP/WS/SSE + Basic 注入
      ├─ 管理员校验 / CSRF（Sec-Fetch-Site、X-Fnos-Adapter、Origin/Referer）/ 健康检查 / 诊断 / 无尾斜杠 308
      └─ 设置同步桥：HTML 响应注入适配脚本 + NAS 快照（PKGVAR/settings/ui-<uid>.json）
  → opencode serve（上游 OpenCode 2.6.7 单文件二进制 · x86 或 arm64，仅 127.0.0.1:PORT）
      ├─ 内置 Rune Web UI（上游原样提供；原生同源凭据）
      ├─ 运行时配置：update:"disable" + experimental.session_asset:true
      └─ SQLite / 私有 workspace（TRIM_PKGVAR）/ fnOS 授权目录
```

**设置同步桥**（不改上游文件，兼容 2.6.x）：

```text
浏览器启动 → 网关返回的 HTML 先执行同源引导脚本
  → 读取 NAS 快照（按 X-Trim-Userid）写入 localStorage
  → boot.js 读取主题/布局/设置 → 首帧即恢复
运行中 → 轮询 localStorage（settings.v*、opencode.global.dat:* 等）
  → 自动 PUT 回 NAS（管理员 + Sec-Fetch-Site/适配器头同源校验 + 合并写入；空状态防误清）
```

更多图与说明：[ARCHITECTURE.md](docs/ARCHITECTURE.md) · [SETTINGS-PERSISTENCE.md](docs/SETTINGS-PERSISTENCE.md)

## 当前版本

| 项 | 值 |
| --- | --- |
| 开发者（上游） | [OpenCode](https://github.com/anomalyco/opencode)（`maintainer = anomalyco/opencode`，`maintainer_url = https://github.com/anomalyco/opencode`） |
| 发布者（打包） | [lujih/fnos-opencode](https://github.com/lujih/fnos-opencode)（`distributor = lujih/fnos-opencode`，`distributor_url = https://github.com/lujih/fnos-opencode`） |
| FPK 版本 | **2.6.7-1**（适配层安全加固；上游 OpenCode 2.6.7） |
| 版本号策略 | 应用/FPK 版本号以 `manifest version` 为准，基线段必须等于上游 OpenCode 版本（当前 `2.6.7-1`，基线 2.6.7；`dev-check.sh`/`verify-fpk.sh` 强制）。纯上游同步用 `X.Y.Z`，仅适配层修复时用 `X.Y.Z-N`。 |
| 上游基线 | OpenCode **2.6.7**（[Release](https://github.com/anomalyco/opencode/releases/tag/v2.6.7)，2026-12-22T10:06:34Z） |
| 上游 x86 | 归档 `opencode-linux-x64.tar.gz`（129,773,307 B，SHA256 `528ca8f31e1260ac12e3a1898227637fec5254fd0286f0b56dbe740b8ba87217`）；二进制 271,288,496 B，SHA256 `e92f7128630d206bd32ae5a8e9adfed106b1c97082ffdc591e742ae6a396d34f`，v2.6.7 |
| 上游 ARM64 | 归档 `opencode-linux-arm64.tar.gz`（127,608,651 B，SHA256 `0dfa90d9c80b232d017b6d14432306e47ed491eb9e99efdf2a8c2b4e261ee184`）；二进制 264,752,120 B，SHA256 `1eeba81d810fff55f6cfbbacbeb566ee8b39c542b21650137000879294643634`（ELF AArch64） |
| 平台 | **x86** 与 **arm**（`os_min_version=1.2.1202`；按设备架构分别安装对应 FPK） |
| 依赖 | `nodejs_v24`（网关）；git/python 为可选自适应，不声明依赖 |
| 浏览器 | 上游 2.6.4+ Web UI 使用标准 async WebAssembly：**Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iOS 17.4+）**；不再要求 JSPI |
| 当前 unsigned 产物 | `dist/opencode-fnos-x86-v2.6.7-1-oc-2.6.7-unsigned.fpk`（132,056,968 B，SHA256 `176fbc9ae47cedca84568984c4f50284786b3ffe6a1264dad4f279e4bf37101b`）<br>`dist/opencode-fnos-arm-v2.6.7-1-oc-2.6.7-unsigned.fpk`（131,231,390 B，SHA256 `9600d12c697b19f967408ca8bbacb77e100bddbd23c0a9dc172ac3508cbbef9c`） |
| 当前 signed 产物 | `sign-build/opencode-fnos-x86-v2.6.7-oc-2.6.7-signed.fpk`（132,056,939 B，SHA256 `a89c4ee1f604957a1e1304a7b5aa38970ea08c3610d58909456f7dbb1065418a`）<br>`sign-build/opencode-fnos-arm-v2.6.7-oc-2.6.7-signed.fpk`（131,234,113 B，SHA256 `f5c57dda853c9533ec1859f310f6d19a235b9e9fb486a7354010135eb62a085d`）；本地签发，不入 git，已通过 `verify-fpk --require-signature` |
| GitHub Release | 最新已发布为 `v2.6.5-1`（x86 + arm unsigned 测试包）；**`v2.6.7` 尚未发布**。按当前决定不配置签名 secrets、不上传 signed；可安装的 signed 包由维护者在本地签发（`sign-build/`，不入 git） |
| fnOS 应用中心 | 1.0.0 已审核；2.0.x/2.1.0 真机问题均已修复；**2.6.7 为当前同步构建**（尚未提交）；商店只提交已真机验证的架构（ARM 待 ARM 设备）；材料见 [STORE-SUBMISSION.md](docs/STORE-SUBMISSION.md) |

> 签名包仅由维护者用 fnOS 开发者证书生成；仓库不包含私钥。没有签名 secrets 时 Release 自动回退为 unsigned 包（仅用于开发/测试；上架应用中心需 signed 包）。

## 安装与使用

### 从 fnOS 应用中心

1. 应用中心搜索 **Fncode for OpenCode**（或手动安装与设备架构匹配的**签名** FPK：x86 设备装 `*-x86-*`，ARM 设备装 `*-arm-*`）；
2. 从桌面入口打开应用（仅管理员账号可见）；使用 Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iOS 17.4+）等受支持浏览器；
3. 在应用内 OpenCode 设置（Providers/Auth）中配置模型/API Key；
4. 如需访问 `/vol1` 文件：应用设置 → **授权目录** → 添加具体子目录 → 重启应用；在「打开项目」输入完整路径（工作区 `PROJECT-PATHS.md` 有清单）。

### 从 GitHub Releases 手动安装

- 下载最新 Release 中**与你设备架构匹配**的 `*.fpk`（`x86` 或 `arm`；`signed` 仅用于应用中心/本地签发，Release 只提供 `unsigned` 测试包）。当前最新 Release 为 `v2.6.5-1`（仅 unsigned 测试包）；`v2.6.7` 已完成本地构建与签名、尚未发布。可安装的 signed 包需由维护者签发或从应用中心获取；
- 应用中心 → 手动安装 → 选择 FPK；首次安装请先确认已安装 `nodejs_v24` 运行时；
- **升级提示**：2.6.1 起 Web UI 为上游内置 Rune 界面（无旧静态 UI）；升级后首次打开会由上游自动迁移 2.5.1 的界面设置/标签页状态；
- **遇到 “OpenCode ran into a problem / range … index out of range for slice…”（Web UI panic）请升级 2.6.7**：该问题属于上游 Rune 运行时崩溃，2.6.3 已包含修复（2.6.7 继续保留）；详见 [VALIDATION.md](docs/VALIDATION.md) §11。
- **2.6.7 继续使用 2.6.4 起的浏览器要求**：不再要求 JSPI，最低 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+；此前因旧浏览器不兼容的用户可重新尝试。

> 安全提示：请只安装来自本仓库 Releases 或 fnOS 应用中心的包；不要公开分享你的设置备份（可能含服务器连接信息）。

## 从源码构建

### 环境要求

- Linux x86_64（推荐 fnOS / Debian 系）；`bash`、`curl`、`tar`、`python3`、`openssl`
- Node.js **24+**；`fnpack` **1.3.3**（[fnOS 打包工具](https://static2.fnnas.com/fnpack/fnpack-1.3.3-linux-amd64)）
- 上游基线：OpenCode **2.6.7**（x86 与 arm64 官方归档；交叉构建 ARM64 包无需 ARM 设备，但需在 ARM 设备上完成运行验证）

```bash
# 1) 获取上游二进制（优先使用 .cache/ 中的官方归档；校验归档与二进制 SHA256）
./scripts/fetch-upstream.sh 2.6.7 all
#    x86 -> app/server/opencode；arm -> app/server/opencode-arm；写入 BASELINE=2.6.7

# 2) 静态检查 + 分架构 staging + 上游一致性门禁 + fnpack --nosign
./scripts/dev-check.sh
./scripts/build-fpk.sh --arch all        # 或 --arch x86 / --arch arm

# 3) 校验产物
./scripts/verify-fpk.sh dist/opencode-fnos-x86-v2.6.7-oc-2.6.7-unsigned.fpk
./scripts/verify-fpk.sh dist/opencode-fnos-arm-v2.6.7-oc-2.6.7-unsigned.fpk
```

**GitHub Actions 自动打包**：`.github/workflows/ci.yml` 在每次 push / PR（或手动 `workflow_dispatch`）自动完成静态检查、下载并校验 x86/arm64 上游二进制、构建 x86 与 arm 两个 FPK；若仓库配置了签名 secrets 且为 main 分支 push，还会自动签名。产物（signed 或 unsigned）与 `SHA256SUMS.txt` 作为 Actions artifact 保存 30 天，可在 Run 页面下载。推送 `v<version>` tag（如 `v2.6.7`）时，`.github/workflows/release.yml` 会再次构建并把产物上传到 GitHub Release。

**签名**（Root / 持有开发者私钥的维护者）：

```bash
bash sign-build/sign.sh                  # 默认 /root/developer.key + sign-build/developer.crt，签 x86 与 arm
# 也可: bash sign-build/sign.sh /path/to/developer.key all /path/to/developer.crt
# 产出: sign-build/opencode-fnos-x86-v2.6.7-oc-2.6.7-signed.fpk
#       sign-build/opencode-fnos-arm-v2.6.7-oc-2.6.7-signed.fpk
```

> 旧的 `sign-build/apps/` 签名输入缓存与 `sign-build/apps` 引导流程已在 2.1.0 移除；`build-fpk.sh` 与 `sign.sh` 都通过 `scripts/stage-app.sh` 临时 staging 生成各架构输入。
> **2.6.7（上游同步）**：同步 OpenCode 2.6.7（x86/ARM64）；适配层无需功能改动（保留 2.6.6-2 的网关 POST 同源判定修复）；浏览器要求沿用 2.6.4 起的 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（免 JSPI）。
> **2.6.5-1（适配层修复）**：网关同源/CSRF 与 WebSocket、并发重启、PID/启动清理、卸载数据、路径/头/日志、许可证入包、13 项集成测试；浏览器要求不变（2.6.4 起免 JSPI）。
> **2.6.5（版本对齐）**：应用/FPK 版本号改为与上游 OpenCode 同步（2.6.5）；manifest 开发者链接指向上游、发布者指向本仓库；同步 OpenCode 2.6.5（浏览器要求放宽、同源反代会话过期修复、Web 粘贴等）；2.2.0 为同一上游 2.6.5 的过渡构建，由 2.6.5 包替代。
> **2.1.0 → 2.2.0（过渡构建）**：首次同步 2.6.5，使用独立打包版本号 2.2.0；随后统一版本号策略为应用版本 = 上游版本。
> **2.0.3 → 2.1.0**：同步 OpenCode 2.6.3（x86 + ARM64 分架构包）；修复 Web UI panic；移除已由上游原生支持的凭据 shim；保留设置同步/媒体/CSRF 修复。
> **2.0.2 → 2.0.3**：启动配置启用 `experimental.session_asset`（修复会话媒体面板）；**2.0.1 → 2.0.2**：修复设置跨地址保存被误拒；**2.0.0 → 2.0.1**：修复同源凭据（已由上游 2.6.3 原生支持）。完整说明见 [DEVELOPMENT.md](docs/DEVELOPMENT.md) 与 [RELEASING.md](docs/RELEASING.md)。

## 仓库结构

```text
.
├── apps/opencode-fnos/          # FPK 打包输入（manifest/cmd/config/wizard/i18n/app/图标）
├── packages/opencode-gateway/   # 零依赖 Node ESM 网关适配层（上游 UI 反代 + 设置同步桥 + 守护）
├── scripts/                     # 下载(fetch-upstream)、暂存(stage-app)、构建、校验、清理、开发自检
├── sign-build/                  # sign.sh、开发者证书（公开）、签名包
├── dist/                        # 当前版本 x86/arm unsigned 包 + SHA256SUMS
├── docs/                        # 架构/状态/安全/隐私/设置同步/验证/上架材料（见下方索引）
├── .github/                     # CI、Release workflow、Issue/PR 模板
├── THIRD-PARTY-LICENSES/        # 上游 OpenCode MIT、Apache-2.0 等许可文本
└── THIRD-PARTY-NOTICES.md       # 第三方组件声明
```

## 文档索引

| 文档 | 内容 |
| --- | --- |
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | 架构、进程、请求链路、生命周期、设置同步桥、分架构发布流水线（含图） |
| [STATUS.md](docs/STATUS.md) | 当前版本、已完成项、已知限制、验证摘要、待办 |
| [UPSTREAM-INTEGRITY.md](docs/UPSTREAM-INTEGRITY.md) | 上游一致性绝对守则、2.6.7 分架构基线证据、两个打包例外、发布门禁 |
| [ADAPTER-BOUNDARY.md](docs/ADAPTER-BOUNDARY.md) | 允许/禁止的适配边界与变更检查清单 |
| [SETTINGS-PERSISTENCE.md](docs/SETTINGS-PERSISTENCE.md) | 设置分层、2.6.x 自动同步范围、排除项、迁移与排障 |
| [USER-GUIDE.md](docs/USER-GUIDE.md) | 安装、模型配置、授权目录、设置同步、浏览器要求、FAQ |
| [DEVELOPMENT.md](docs/DEVELOPMENT.md) | 开发环境、分架构构建、本地联调、约定 |
| [RELEASING.md](docs/RELEASING.md) | 版本/标签/GitHub Release/fnOS 应用中心发布流程（x86 + arm） |
| [SECURITY.md](docs/SECURITY.md) · [PRIVACY.md](docs/PRIVACY.md) | 安全控制、威胁模型、数据流与本地存储 |
| [AUTHORIZED-DIRECTORIES.md](docs/AUTHORIZED-DIRECTORIES.md) | 私有工作区、授权目录、权限边界与排障 |
| [VALIDATION.md](docs/VALIDATION.md) | 当前验证记录（构建门禁、UI 反代、设置同步、迁移、媒体、崩溃修复说明） |
| [ADAPTER-REVIEW.md](docs/ADAPTER-REVIEW.md) · [ADAPTER-REVIEW-500.md](docs/ADAPTER-REVIEW-500.md) | 适配层审查报告（完整版；500 字版为 2.6.5-1 历史） |
| [REVIEW-2.6.7.md](docs/REVIEW-2.6.7.md) | **当前**：v2.6.7 全面审查报告（飞牛规范、网关安全、供应链/构建、文档与测试；含分级问题与处理顺序） |
| [REMEDIATION-PLAN-2.6.7.md](docs/REMEDIATION-PLAN-2.6.7.md) | **当前**：2.6.7 审查问题汇总与分批修复计划（B0–B6、验收标准、版本路线、任务清单） |
| [REVIEW-2.6.5.md](docs/REVIEW-2.6.5.md) | 历史：v2.6.5 全面审查报告（飞牛规范、网关安全、构建发布、文档一致性；含已修/待修分级） |
| [REMEDIATION-PLAN-2.6.5.md](docs/REMEDIATION-PLAN-2.6.5.md) | 历史：v2.6.5 问题汇总与详细修复计划（版本策略、批次、验收标准、测试与发布） |
| [STORE-SUBMISSION.md](docs/STORE-SUBMISSION.md) | 上架表单、审核说明、x86/arm 提交与截图清单 |
| [NEXT-STEPS.md](docs/NEXT-STEPS.md) | 当前待办与后续路线 |
| [CHANGELOG.md](CHANGELOG.md) | 版本变更记录 |
| [BUGREPORT-FNOS-ACL.md](docs/BUGREPORT-FNOS-ACL.md) | fnOS 卸载后 ACL 残留问题记录（平台侧） |
| [ICON-DESIGN.md](docs/ICON-DESIGN.md) | 图标设计说明 |
| [diagrams/](docs/diagrams/) | Mermaid 源码与 PNG |

## 上游一致性（重要）

**绝对守则：OpenCode 与上游完全一致，不修改任何代码/二进制/数据库/UI 文件。** 自 2.6.3 起仅保留两个打包/适配例外：

1. **上游运行时配置**（通过上游支持的 `OPENCODE_DISABLE_AUTOUPDATE=1` + `OPENCODE_CONFIG_CONTENT`）：`{"update":"disable"}` 禁用自更新，避免包内二进制被替换；`{"experimental":{"session_asset":true}}` 启用上游实验性会话资产索引（2.6.x 默认关闭；2.0.3 起默认开启，会话媒体面板需要）；均为上游支持的配置项，不改代码/文件；
2. **适配脚本注入**（设置同步 + 写入同源校验头）：网关在**代理返回的 HTML 响应**中插入同源 `<script src="…/__gateway/ui-settings-bootstrap.js">`；该脚本在页面启动前执行，从 NAS 恢复/回写全局 UI 设置，并在保存时携带 `X-Fnos-Adapter: ui-sync` 头以通过 fnOS 网关 Host 改写场景下的同源校验（2.6.3 起同源凭据由上游原生发送，2.0.1 的 fetch 凭据 shim 已移除）。上游源码、二进制、内置 UI 文件在磁盘/包内保持原样。

> 2.6.1 起上游 UI 已内置在二进制中并由 `opencode serve` 直接提供，**不再需要**旧版的 `--base` UI 构建；不再打包 `server/ui` 静态文件，`verify-fpk.sh` 会拒绝包含 `server/ui` 的包。
> 构建/签名会运行 `scripts/dev-check.sh` 与 `scripts/verify-upstream-integrity.sh`；`verify-fpk.sh` 校验包内二进制 SHA256、`server/UPSTREAM-INFO.json` 与分架构基线。详见 [UPSTREAM-INTEGRITY.md](docs/UPSTREAM-INTEGRITY.md)。

## 参与贡献

欢迎 Issue、PR、文档修正与真机验证反馈：

- 提交前请先读 [CONTRIBUTING.md](CONTRIBUTING.md) 与 [ADAPTER-BOUNDARY.md](docs/ADAPTER-BOUNDARY.md)；
- 运行 `./scripts/dev-check.sh`；涉及构建/发布改动请补充 [VALIDATION.md](docs/VALIDATION.md) 记录；
- 请勿提交私钥、API Key、授权目录中的个人文件；安全问题请走 [SECURITY.md](SECURITY.md) 的私下渠道；
- 社区准则见 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)；问题与支持见 [SUPPORT.md](SUPPORT.md)。

## 已知限制

- 支持 **x86_64** 与 **ARM64**（分别打包；ARM64 包在 x86 构建机上无法运行验证，需在 ARM 设备上复验）；依赖 `nodejs_v24`；
- **浏览器要求**：上游 2.6.4+ Rune Web UI 使用标准 async WebAssembly，最低 Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iPhone/iPad 需 iOS 17.4+）；不再要求 JSPI；低于该版本可能显示上游不支持浏览器提示；
- UI 由上游二进制提供，网关必须同时反代 `/api` 与静态 UI 路径；上游若更改 HTML 注入点/路由约定，需重新验证与适配；
- 设置自动同步覆盖 `opencode.global.dat:*` 等全局 UI 偏好，**不含**按访问源哈希隔离的窗口/标签页状态（`opencode.window.*`、`opencode.tabs.live.*`）、草稿（IndexedDB）、`prompt-history.v1`、`server` 等；这些仍遵循上游的按 origin/设备行为；
- 设置跨地址同步首次迁移时，请先在要保留设置的原地址打开应用并等待 2–3 秒，再打开另一个地址；旧版遗留的本地 dirty 标记会被较新的 NAS 快照覆盖；
- 2.0.3 起默认启用上游实验性会话资产索引（`experimental.session_asset`），会为会话中出现的图片/视频/音频/文档建立本地索引；如不需要可反馈；
- 2.6.7 的 x86 包已在本地通过模拟 fnOS 网关/Chromium 1255 验证（2.6.7 UI、双 origin 设置同步、Service Worker、Cookie/头处理）；14 项网关集成测试通过；ARM64 包仅完成哈希、ELF 架构与 FPK 完整性校验，无 ARM 真机，商店不提交 ARM；
- 授权目录为整目录授权；AI 读取内容会发送给你配置的模型服务商；
- fnOS 卸载后可能残留旧目录 ACL（平台行为，见 [BUGREPORT-FNOS-ACL.md](docs/BUGREPORT-FNOS-ACL.md)）。

## 许可与致谢

- 本项目代码：[MIT](LICENSE)；
- 上游 [OpenCode](https://github.com/anomalyco/opencode)：MIT；本仓库随附 [OpenCode-MIT.txt](THIRD-PARTY-LICENSES/OpenCode-MIT.txt)；
- 网关适配层思路/骨架参考 [FNOSP/fnos-dsh](https://github.com/FNOSP/fnos-dsh) 的 `@tnnevol/fnos-gateway`（Apache-2.0）；本仓库随附 [Apache-2.0.txt](THIRD-PARTY-LICENSES/Apache-2.0.txt)；详细声明见 [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) 与 `apps/opencode-fnos/app/NOTICE`；
- 打包格式与规范遵循飞牛 fnOS 开发者文档；应用图标为 OpenCode 窗口与 fnOS 牛角元素融合的社区设计，非官方 logo。

<p align="center"><sub>Fncode for OpenCode — unofficial community packaging. OpenCode is a trademark of Anomaly.</sub></p>
