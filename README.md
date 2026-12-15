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
  <img src="https://img.shields.io/badge/OpenCode-2.5.1-000000" alt="OpenCode 2.5.1">
  <img src="https://img.shields.io/badge/FPK-1.0.20-2F6FED" alt="FPK 1.0.20">
  <img src="https://img.shields.io/badge/Node.js-24%2B-339933?logo=node.js&logoColor=white" alt="Node.js 24+">
  <img src="https://img.shields.io/badge/Platform-x86-555555" alt="x86">
</p>

<p align="center">将原生 <a href="https://github.com/anomalyco/opencode">OpenCode</a> 打包为飞牛 fnOS 原生应用（FPK）——通过统一网关在 NAS 上运行 AI 编码代理。</p>

> **非官方社区项目**：本项目与 Anomaly 无隶属或背书关系；OpenCode 商标归 Anomaly 所有。应用免费、不含模型服务，需自备模型 API Key，模型费用由你选择的服务商收取。

---

## 项目简介

**Fncode for OpenCode** 把 OpenCode 的官方 CLI/Server 发行版与官方 Web UI 以 **fnOS Native 应用** 形态运行在飞牛 NAS 上：

- OpenCode 以 `opencode serve` 后台运行，仅监听 `127.0.0.1`，由 fnOS 统一网关 `/app/opencode-fnos` 暴露 Web UI；
- **不动上游一行代码**：上游源码、二进制、数据库、UI 文件保持原样；只做 fnOS 生命周期、统一网关、设置同步与打包适配（见 [上游一致性](docs/UPSTREAM-INTEGRITY.md)）；
- 权限与模型/Provider 配置全部使用 **OpenCode 原生能力**；文件访问受 fnOS「授权目录」+ ACL 约束；
- 界面设置自动同步到 NAS：换网络/地址、清浏览器缓存、换设备后不再恢复默认。

## 核心能力

| 能力 | 说明 |
| --- | --- |
| fnOS Native 应用 | FPK 安装/升级/卸载、`run-as: package`（非 root）、统一网关入口、应用中心生命周期 |
| 完整 OpenCode Web UI | 官方 UI 以 `--base=/app/opencode-fnos/` 构建，由网关托管；会话、终端、文件、模型设置全部保留 |
| 原生权限模型 | OpenCode 原生 `allow/ask/deny` 与界面确认；应用不注入自定义权限规则 |
| 模型/Provider 原生配置 | 在应用内 OpenCode 设置中配置 Provider/API Key/baseURL，支持多模型；凭据由 OpenCode 原生存储（`PKGVAR`，0600） |
| 私有工作区 + 授权目录 | 默认私有 `workspace/default-project`；`/vol1` 文件需在应用设置授权具体目录（fnOS ACL） |
| 设置自动同步（v1.0.19+） | 网关在页面启动前从 NAS 快照恢复界面设置，改动自动回写；排除服务器连接/工作区/草稿；换地址、清缓存、换设备自动恢复 |
| 统一网关与安全加固 | 仅管理员入口、Basic 注入、CSRF/同源校验、路径规范化 + percent-encode、日志轮转、子进程环境脱敏、优雅关闭 |
| 上游一致性门禁 | 二进制 SHA256、UI index 哈希、无 patch/上游源码副本；包内 `UPSTREAM-INFO.json` 审计元数据；`dev-check` + `verify-*` |
| 本机运行时自适应 | 若本机安装了 Git / Python 3.14 应用则优先使用，否则回退系统命令；不声明强依赖 |
| 可恢复 | 残留子进程清理、端口自动切换并持久化（升级/重装保留）、升级前备份 SQLite、恢复页、健康检查 |

## 架构总览

![系统架构](docs/diagrams/system-architecture.png)

```text
浏览器（任意网络/地址）
  → fnOS 统一网关 /app/opencode-fnos → target/app.sock
  → gateway-proxy.mjs（Node 24）
      ├─ 静态 UI（上游 Web UI，--base 构建）
      ├─ /api /auth /openapi.json HTTP/WS/SSE 反代 + Basic 注入
      ├─ 管理员校验 / CSRF / 健康检查 / 诊断
      └─ 设置同步桥：HTML 响应注入适配脚本 + NAS 快照（PKGVAR/settings/ui-<uid>.json）
  → opencode serve（上游 Bun 单文件，仅 127.0.0.1:PORT）
  → SQLite / 私有 workspace（TRIM_PKGVAR）/ fnOS 授权目录
```

**设置同步桥**（v1.0.19+，不改上游文件）：

![设置同步桥](docs/diagrams/settings-sync.png)

更多图与说明：[ARCHITECTURE.md](docs/ARCHITECTURE.md) · [SETTINGS-PERSISTENCE.md](docs/SETTINGS-PERSISTENCE.md)

## 当前版本

| 项 | 值 |
| --- | --- |
| FPK 版本 | **1.0.20** |
| 上游基线 | OpenCode **2.5.1**（二进制 SHA256 `68a16c6e…`） |
| 平台 | x86（`os_min_version=1.2.1202`） |
| 依赖 | `nodejs_v24`（网关）；git/python 为可选自适应，不声明依赖 |
| GitHub Release | `v1.0.20`：签名包（如已配置签名 secrets）或 unsigned 包 + `SHA256SUMS.txt` |
| fnOS 应用中心 | 1.0.0 已通过审核；1.0.20 更新提交材料见 [STORE-SUBMISSION.md](docs/STORE-SUBMISSION.md) |

> 签名包仅由维护者用 fnOS 开发者证书生成；仓库不包含私钥。没有签名 secrets 时 Release 自动回退为 unsigned 包（仅用于开发/测试；上架应用中心需 signed 包）。

## 安装与使用

### 从 fnOS 应用中心

1. 应用中心搜索 **Fncode for OpenCode**（或手动安装 Release 中的签名 FPK）；
2. 从桌面入口打开应用（仅管理员账号可见）；
3. 在应用内 OpenCode 设置（Providers/Auth）中配置模型/API Key；
4. 如需访问 `/vol1` 文件：应用设置 → **授权目录** → 添加具体子目录 → 重启应用；在「打开项目」输入完整路径（工作区 `PROJECT-PATHS.md` 有清单）。

### 从 GitHub Releases 手动安装

- 下载最新 Release 的 `*.fpk`（`signed` 为应用中心包；`unsigned` 仅本地测试）；
- 应用中心 → 手动安装 → 选择 FPK；首次安装请先确认已安装 `nodejs_v24` 运行时；
- 详细步骤与 FAQ：[USER-GUIDE.md](docs/USER-GUIDE.md)。

> 安全提示：请只安装来自本仓库 Releases 或 fnOS 应用中心的包；不要公开分享你的设置备份（可能含服务器连接信息）。

## 从源码构建

### 环境要求

- Linux x86_64（推荐 fnOS / Debian 系）；`bash`、`curl`、`tar`、`python3`、`openssl`
- Node.js **24+**；Bun **1.4.4**（构建上游 Web UI）；`fnpack` **1.3.3**（[fnOS 打包工具](https://static2.fnnas.com/fnpack/fnpack-1.3.3-linux-amd64)）
- 上游基线：OpenCode **2.5.1**

```bash
# 1) 获取上游二进制（自动校验官方 SHA256SUMS）与源码（tag 归档）
./scripts/fetch-upstream.sh 2.5.1 x64-baseline
./scripts/fetch-upstream-source.sh 2.5.1

# 2) 用官方参数构建 Web UI（不修改上游源码）
./scripts/build-ui.sh 2.5.1

# 3) 静态检查 + 组装 + 上游一致性门禁 + fnpack --nosign
./scripts/dev-check.sh
./scripts/build-fpk.sh

# 4) 校验产物
./scripts/verify-fpk.sh dist/opencode-fnos-x86-v1.0.20-oc-2.5.1-unsigned.fpk
```

**签名**（Root / 持有开发者私钥的维护者）：

```bash
bash sign-build/sign.sh /path/to/developer.key
# 产出 sign-build/opencode-fnos-x86-v<版本>-oc-<上游>-signed.fpk
```

> 维护者本地若已有 `sign-build/apps/` 缓存，`build-fpk.sh` 会自动复用，无需重复下载/构建上游（缓存不入 git）。完整开发与发布说明见 [DEVELOPMENT.md](docs/DEVELOPMENT.md) 与 [RELEASING.md](docs/RELEASING.md)。

## 仓库结构

```text
.
├── apps/opencode-fnos/          # FPK 打包输入（manifest/cmd/config/wizard/i18n/app/图标）
├── packages/opencode-gateway/   # 零依赖 Node ESM 网关适配层（设置同步桥/反代/生命周期守护）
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
| [UPSTREAM-INTEGRITY.md](docs/UPSTREAM-INTEGRITY.md) | 上游一致性绝对守则、基线证据、三个打包例外、发布门禁 |
| [ADAPTER-BOUNDARY.md](docs/ADAPTER-BOUNDARY.md) | 允许/禁止的适配边界与变更检查清单 |
| [SETTINGS-PERSISTENCE.md](docs/SETTINGS-PERSISTENCE.md) | 设置分层、自动同步、排除项、边界与排障 |
| [USER-GUIDE.md](docs/USER-GUIDE.md) | 安装、模型配置、授权目录、设置同步、FAQ |
| [DEVELOPMENT.md](docs/DEVELOPMENT.md) | 开发环境、构建流程、本地联调、约定 |
| [RELEASING.md](docs/RELEASING.md) | 版本/标签/GitHub Release/fnOS 应用中心发布流程 |
| [SECURITY.md](docs/SECURITY.md) · [PRIVACY.md](docs/PRIVACY.md) | 安全控制、威胁模型、数据流与本地存储 |
| [AUTHORIZED-DIRECTORIES.md](docs/AUTHORIZED-DIRECTORIES.md) | 私有工作区、授权目录、权限边界与排障 |
| [VALIDATION.md](docs/VALIDATION.md) | 当前验证记录（构建门禁、设置同步、适配层、i18n） |
| [ADAPTER-REVIEW.md](docs/ADAPTER-REVIEW.md) · [ADAPTER-REVIEW-500.md](docs/ADAPTER-REVIEW-500.md) | 适配层审查报告（完整版 / 500 字版） |
| [STORE-SUBMISSION.md](docs/STORE-SUBMISSION.md) | 上架表单、审核说明、截图与规则对照 |
| [NEXT-STEPS.md](docs/NEXT-STEPS.md) | 当前待办与后续路线 |
| [CHANGELOG.md](CHANGELOG.md) | 版本变更记录 |
| [BUGREPORT-FNOS-ACL.md](docs/BUGREPORT-FNOS-ACL.md) | fnOS 卸载后 ACL 残留问题记录（平台侧） |
| [ICON-DESIGN.md](docs/ICON-DESIGN.md) | 图标设计说明 |
| [diagrams/](docs/diagrams/) | Mermaid 源码与 PNG |

## 上游一致性（重要）

**绝对守则：OpenCode 与上游完全一致，不修改任何代码/二进制/数据库/UI 文件。** 仅保留三个打包/适配例外：

1. UI 使用官方 `--base=/app/opencode-fnos/` 构建参数；
2. 禁用自更新（`OPENCODE_DISABLE_AUTOUPDATE=1` + `update:"disable"`）；
3. 设置同步适配脚本由**网关在 HTML 响应中注入**（上游 `index.html`/`_assets` 磁盘与包内保持原样）。

构建/签名会运行 `scripts/dev-check.sh` 与 `scripts/verify-upstream-integrity.sh`；`verify-fpk.sh` 校验包内 UI 哈希与 `server/UPSTREAM-INFO.json`。详见 [UPSTREAM-INTEGRITY.md](docs/UPSTREAM-INTEGRITY.md)。

## 参与贡献

欢迎 Issue、PR、文档修正与真机验证反馈：

- 提交前请先读 [CONTRIBUTING.md](CONTRIBUTING.md) 与 [ADAPTER-BOUNDARY.md](docs/ADAPTER-BOUNDARY.md)；
- 运行 `./scripts/dev-check.sh`；涉及构建/发布改动请补充 [VALIDATION.md](docs/VALIDATION.md) 记录；
- 请勿提交私钥、API Key、授权目录中的个人文件；安全问题请走 [SECURITY.md](SECURITY.md) 的私下渠道；
- 社区准则见 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)；问题与支持见 [SUPPORT.md](SUPPORT.md)。

## 已知限制

- 仅 x86；依赖 `nodejs_v24`；
- 授权目录为整目录授权；AI 读取内容会发送给你配置的模型服务商；
- 设置自动同步在打开/刷新页面时恢复；已打开的其他地址/设备不会实时热更新；多设备按最后写入为准；
- 上游升级若改 `<head>` 结构，注入自动降级（页面照常，不同步）；每次升级需跑冒烟测试；
- fnOS 卸载后可能残留旧目录 ACL（平台行为，见 [BUGREPORT-FNOS-ACL.md](docs/BUGREPORT-FNOS-ACL.md)）。

## 许可与致谢

- 本项目代码：[MIT](LICENSE)；
- 上游 [OpenCode](https://github.com/anomalyco/opencode)：MIT；本仓库随附 [OpenCode-MIT.txt](THIRD-PARTY-LICENSES/OpenCode-MIT.txt)；
- 网关适配层思路/骨架参考 [FNOSP/fnos-dsh](https://github.com/FNOSP/fnos-dsh) 的 `@tnnevol/fnos-gateway`（Apache-2.0）；本仓库随附 [Apache-2.0.txt](THIRD-PARTY-LICENSES/Apache-2.0.txt)；详细声明见 [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) 与 `apps/opencode-fnos/app/NOTICE`；
- 打包格式与规范遵循飞牛 fnOS 开发者文档；应用图标为 OpenCode 窗口与 fnOS 牛角元素融合的社区设计，非官方 logo。

<p align="center"><sub>Fncode for OpenCode — unofficial community packaging. OpenCode is a trademark of Anomaly.</sub></p>
