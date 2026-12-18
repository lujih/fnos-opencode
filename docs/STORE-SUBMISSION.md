# 上架提交材料包（v2.1.0 / OpenCode 2.6.3，x86 + ARM64）

> 状态：v1.0.0 已通过审核；**本轮为 v2.1.0 更新提交（需分别提交 x86 与 arm 两个架构包）**。真机历史问题 2.0.0/2.0.1/2.0.2/2.0.3 均已修复；2.1.0 同步 OpenCode 2.6.3 并修复 Web UI 运行时越界 panic（“OpenCode ran into a problem / range … index out of range for slice”），新增 ARM64 平台包，移除已被上游原生支持的凭据 shim。签名包由维护者 Root 执行 `sign-build/sign.sh` 生成（预期 `sign-build/opencode-fnos-x86-v2.1.0-oc-2.6.3-signed.fpk` 与 `sign-build/opencode-fnos-arm-v2.1.0-oc-2.6.3-signed.fpk`）。
> 关联：[PRIVACY.md](PRIVACY.md)、[SECURITY.md](SECURITY.md)、[AUTHORIZED-DIRECTORIES.md](AUTHORIZED-DIRECTORIES.md)、[SETTINGS-PERSISTENCE.md](SETTINGS-PERSISTENCE.md)、[UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)、[VALIDATION.md](VALIDATION.md)

---

## 1. 包与版本

| 项 | 值 |
| --- | --- |
| 应用名（注册包名） | `opencode-fnos` |
| 显示名 | `Fncode for OpenCode` |
| 本次版本 | **2.1.0**（OpenCode 2.6.3 同步 + x86/ARM64 + Web UI 崩溃修复） |
| 平台 | **x86** 与 **arm**（ARM64；两个独立 FPK） |
| 运行基线 | OpenCode **2.6.3**（x86 归档 SHA256 `26959fd6…`、二进制 `ad17f724…`；arm64 归档 `f540910c…`、二进制 `66fcf3d8…`；均与官方 `SHA256SUMS` 一致） |
| **签字包（本次提交）** | 预期 `sign-build/opencode-fnos-x86-v2.1.0-oc-2.6.3-signed.fpk`、`sign-build/opencode-fnos-arm-v2.1.0-oc-2.6.3-signed.fpk`（Root 运行 `sign-build/sign.sh` 生成） |
| unsigned 包 | `dist/opencode-fnos-x86-v2.1.0-oc-2.6.3-unsigned.fpk`：**130,752,692 B**，SHA256 `807f68d3670c6975988ee35ffc9de6e1328db88752732134858bb4ff82bed1e6`<br>`dist/opencode-fnos-arm-v2.1.0-oc-2.6.3-unsigned.fpk`：**129,916,388 B**，SHA256 `cd90c679de7cd8e2a6e136c866c5efb7963d3fb08f452c86cad1e4717866e0cf` |
| 依赖 | `nodejs_v24`（网关）；git/python 为可选自适应，不声明依赖 |
| 上游一致性 | 上游二进制/内置 Rune UI 未修改；按架构分别校验归档与二进制；包内无 `server/ui`；运行时配置仅用上游支持项（`update:"disable"` + `experimental.session_asset`）；2.1.0 移除了凭据 shim（2.6.3 原生支持同源凭据） |
| 浏览器要求 | 上游 Rune Web UI 需要 Wasm JSPI：Chrome/Edge 137+、Firefox 153+、Safari 27+（iPhone/iPad 需 iOS 27+） |

**上传步骤**：开发者中心 → 应用 `opencode-fnos` → 分别上传 `x86` 与 `arm` 的 v2.1.0 签名包 → 等待解析（确认版本 2.1.0、架构、签名通过）。如需只更新其中一种架构，请确认商店允许分架构发布；建议两种都提交（ARM 包需先在 ARM 真机验证）。

如需重新签名（Root 终端；默认签两个架构）：

```bash
bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
# 或只签一个架构：bash sign-build/sign.sh /root/developer.key arm
```

---

## 2. 表单字段

| 字段 | 填写内容 |
| --- | --- |
| 应用名称 | `Fncode for OpenCode` |
| 版本号 | `2.1.0` |
| 上架类型 | 更新版本 |
| 开发者 / 发布者 | 与账号/manifest `maintainer`/`distributor` 一致 |
| 平台 | `x86` 与 `arm`（分别上传对应 FPK） |
| fpk 文件 | 上述 v2.1.0 x86 / arm 签名包 |
| 更新说明 | `2.1.0：同步 OpenCode 2.6.3，修复 Web UI 运行时越界崩溃；新增 ARM64 包；含设置同步/会话媒体修复；请安装匹配架构的包` |

### 备注（建议）

```
社区维护的 fnOS 原生 OpenCode 打包版（非官方）。
2.1.0：同步上游 OpenCode 2.6.3（原生同源凭据、Rune Web UI 运行时越界崩溃修复、启动 Wasm 预热保护）；移除不再需要的凭据 shim。
新增 ARM64（arm）平台包，与 x86 分架构发布，请安装匹配设备架构的包。
保留：默认启用 experimental.session_asset（会话媒体面板）、设置跨地址自动同步（含 Host 改写 CSRF 修复）。
同步上游 OpenCode 2.6.3：Web UI（Rune）由上游二进制内置提供、网关按前缀反代；不改上游代码/二进制/内置 UI。
统一网关接入、仅监听 127.0.0.1、无公网端口、非 root、权限遵循 OpenCode 原生模型。
应用免费，不含模型服务：用户需自备 Key，费用由服务商收取。
审核验证无需 Key：应用启动、统一网关访问、界面加载、应用设置、授权目录、诊断页、设置同步、会话媒体 API（200）；AI 对话需自备 Key。
需支持 Wasm JSPI 的现代浏览器（Chrome/Edge 137+、Firefox 153+、Safari 27+；iPhone/iPad 需 iOS 27+）。
```

---

## 3. 商店文案

### 应用介绍（manifest desc，包内已生效）

> 应用免费；不含模型服务，需自备模型 API Key，模型费用由第三方模型服务商收取，本应用不代收任何费用。
> 社区维护的 fnOS 原生 OpenCode 打包版：在 NAS 上运行 AI 编码代理，通过统一网关访问 Web 界面（支持 x86 与 ARM64，按设备架构分别安装）。
> 说明：1）非官方应用，与 Anomaly 无隶属或背书关系；OpenCode 商标归 Anomaly 所有；2）AI 会按授权执行命令、读写文件，并可能把相关内容发送给你配置的模型服务商；3）需要外网访问模型服务；默认仅监听本机、通过统一网关访问；权限遵循 OpenCode 原生模型。

> 商店详情页/客服说明建议补充：2.0.0/2.0.1/2.0.2 的问题请升级 2.1.0；如遇 “OpenCode ran into a problem / range … index … out of range for slice…” Web UI 崩溃请升级 2.1.0；x86 与 ARM 设备请下载/安装对应架构；浏览器要求（Chrome/Edge 137+、Firefox 153+、Safari 27+、iOS 27+）。

### 本次更新说明（manifest changelog）

> 2.1.0：同步上游 OpenCode 2.6.3（Web UI 原生同源凭据、Rune 运行时崩溃修复、启动预热保护）；新增 ARM64（arm）平台包，与 x86 分架构发布；继续默认启用实验性 session_asset；移除已由上游原生支持的凭据 shim；保留设置跨地址同步与网关 Host 改写 CSRF 修复。

### 非官方声明与费用声明

- 非官方声明落点：manifest desc、商店介绍（同 desc）、仓库 README、审核说明、表单备注；
- 费用声明：desc 第一句已写明免费/不含模型服务/需自备 Key/第三方收费；
- 名称不以「飞牛」开头；显示名 `Fncode for OpenCode`。

---

## 4. 审核说明（≤500 字，直接复制）

### 4.1 完整版（486 字，含标点）

```
【更新内容】2.1.0：同步上游 OpenCode 2.6.3：上游原生发送同源凭据、修复 Rune Web UI 运行时越界崩溃（“OpenCode ran into a problem / range … index out of range for slice”同类 panic）；移除不再需要的凭据 shim。新增 ARM64（arm）平台包，与 x86 分架构发布，请安装匹配设备架构的包。继续默认启用 experimental.session_asset（会话媒体）与设置跨地址自动同步。
【验证】x86 经模拟 fnOS 网关/Chromium 验证 UI、设置同步、会话资产；ARM64 完成归档/二进制哈希与 ELF/FPK 校验（待 ARM 真机复验）；需支持 Wasm JSPI 的现代浏览器（Chrome/Edge 137+、Firefox 153+、Safari 27+）。
【安全】非 root、仅 127.0.0.1、统一网关、仅管理员；授权目录/ACL；上游代码/二进制/内置 UI 未改；仅通过上游配置项启用 session_asset。
```

### 4.2 极简版（398 字）

```
【更新说明】2.1.0：同步上游 OpenCode 2.6.3（原生同源凭据、修复 Rune Web UI 运行时越界崩溃：OpenCode ran into a problem / range … index out of range for slice，并加固启动 Wasm 预热）；移除不再需要的凭据 shim。新增 ARM64（arm）平台包，与 x86 分架构发布，请安装匹配设备架构的包。继续默认启用 experimental.session_asset 与设置跨地址自动同步。验证：x86 经模拟 fnOS 网关/Chromium 验证 UI、设置同步、会话资产；ARM64 完成归档/二进制哈希、ELF 与 FPK 校验（待 ARM 真机复验）。需支持 Wasm JSPI 的现代浏览器。安全：非 root、仅 127.0.0.1、统一网关、仅管理员；授权目录/ACL；上游未改。
```

### 4.3 首次安装审核说明（v1.0.0 历史沿用）

```
【应用】Fncode for OpenCode 是开源 OpenCode 的社区 fnOS 原生打包版，非官方应用。经统一网关提供 AI 编码代理 Web 界面：会话、终端、文件读写；私有工作区仅应用可见；可在应用设置授权 /vol1 下具体目录。
【验证（无需 Key）】1.安装后从桌面入口打开，应显示 OpenCode 界面；2.应用设置→可访问文件，添加一个 /vol1 目录并保存，重启应用；3.管理员打开 /app/opencode-fnos/__gateway/diagnostics，授权目录应为 readable:true；4.新建会话界面正常（未配 Key 不会请求模型，属预期）；5.AI 对话需用户自备模型 Key，应用免费、不含模型服务、不代收费用。
【安全】非 root；仅监听 127.0.0.1；仅 Unix Socket 接入网关；仅管理员可见入口；权限遵循 OpenCode 原生模型；文件访问受 fnOS 授权目录与 ACL 约束；无公网端口、无自更新。
```

---

## 5. 7 条规则证据对照

| # | 规则 | 证据/落点 |
| --- | --- | --- |
| 1 | root 应用无法上架 | `config/privilege`: `run-as=package`；进程属主 `opencode-fnos` |
| 2 | 鉴权优先统一网关、不监听公网端口 | `app/ui/config`: iframe + gatewayPrefix `/app/opencode-fnos` + gatewaySocket；`checkport=false`；upstream 仅 `127.0.0.1:PORT`；网关仅 Unix Socket；UI/API/WS 均经统一网关反代 |
| 3 | platform 与提交前自测一致 | x86 包 `platform=x86`（已真机多轮验证）；arm 包 `platform=arm`（构建/校验通过，**待 ARM 真机运行验证**）；manifest 与包内 `UPSTREAM-INFO.json` 的 arch/platform 一致 |
| 4 | 文件读写路径安全 | 网关路径解码+normalize+拒绝 `..`、转发前 percent-encode；OpenCode 原生权限（敏感操作确认）+ fnOS 授权目录/ACL；`docs/AUTHORIZED-DIRECTORIES.md` |
| 5 | 付费内容首行声明 | desc 第一句：免费/不含模型服务/需自备 Key/第三方收费；表单备注与审核说明同步 |
| 6 | 版本号三段式 + 更新升版 | manifest `2.1.0`；2.0.3→2.1.0 同步上游 + 新架构 + 崩溃修复 |
| 7 | 名称不得以「飞牛」开头 | 显示名 `Fncode for OpenCode`；非官方声明五处 |
| 非 7 条 | 介绍/截图/更新说明一致；依赖/配置错误可预期；签名包真机复验；只暴露必要能力 | 截图用最终 v2.1.0 签名包真机拍摄；新 UI 需现代浏览器（JSPI）明示；未配 Key 时 UI 正常且不请求模型；网关仅暴露反代路径与管理员本地接口；会话资产 API 经统一网关鉴权；ARM 包需 ARM 设备验证 |

---

## 6. 商店截图清单（需真机拍摄，≥4 张）

| # | 场景 | 要求 |
| --- | --- | --- |
| 1 | 应用首屏/首页（Rune UI） | 可见 Fncode for OpenCode 新界面与统一网关地址；截全屏 |
| 2 | 会话对话 | 显示模型名与流式回复；**不得出现 API Key、密码、个人目录/隐私内容** |
| 3 | 终端或文件树 | 展示 PTY/项目文件能力；路径用示例目录（如 workspace），不要暴露个人路径 |
| 4 | 应用设置（授权目录） | 展示授权目录与说明（端口/模型不在向导中）；目录名可打码 |
| 附 | 应用详情页截图 | 应用中心 → 本应用详情页（应用名/版本 2.1.0/平台可见） |

> 截图必须用**最终 v2.1.0 签名包**在真机拍摄（2.0.0/2.0.1/2.0.2/2.0.3 有已知问题，勿用旧包）。ARM 版如需商店截图，请在 ARM 真机用 arm 包拍摄。

---

## 7. 提交流程

1. 维护者 Root 运行 `sign-build/sign.sh`，生成 x86 与 arm 两个签名包并各自通过 `verify-fpk.sh`；
2. 开发者中心 → 应用 `opencode-fnos` → 上传 v2.1.0 签名包（x86、arm 分别提交）→ 等待解析（确认版本 2.1.0、platform、签名通过）；
3. 更新商店截图与更新说明；旧 2.0.0/2.0.1/2.0.2/2.0.3 如已上传/发布，标记被 2.1.0 替代；
4. 粘贴审核说明（§4.1 或 §4.2）→ 提交审核；
5. 审核通过 → 待发布 → **发布上线**；
6. 上线后真机复验（x86）：升级、界面加载、API/WS、终端、多地址设置同步、会话媒体面板、**长时间/子代理会话无崩溃**、旧设置迁移、授权目录、中文文件；ARM 设备复验安装与启动/核心流程。

---

## 8. 后续更新节奏

- 商店只跟里程碑（4–8 周/版或上游基线变化），不跟上游每周版本；
- 每次更新：改 manifest `version`/changelog → `dev-check` → `fetch-upstream.sh`/`build-fpk.sh --arch all` → 签名 → 上传解析 → 审核；
- 上游基线变更按变更级别更新 baseline（`docs/upstream-baseline.json` 分架构）、`BASELINE`、desc/changelog；
- 更新后清理旧包：`scripts/clean.sh`。
