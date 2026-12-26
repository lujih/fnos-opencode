# 上架提交材料包（v2.6.7-2 已签名并真机验证，可提交；v2.6.5-1 内容为历史模板）

> **2.6.7-2 状态（2026-12-26）**：**2.6.7-2 已由 Root 签名并安装真机验证**；用户确认真机终端/消息发送、媒体面板、Service Worker、授权目录、中文文件名、应用中心/向导文案正常，**设置跨地址同步已修复、重启自启动正常**。2.6.7-1 的设置同步回归已修复（网关测试 21/21、mock/真实上游 e2e 通过）。旧版本由构建/签名脚本自动清理，不再备份。GitHub Release [`v2.6.7-2`](https://github.com/lujih/fnos-opencode/releases/tag/v2.6.7-2) 已发布（仅 unsigned 测试包）。真机截图中的授权目录页与应用详情页仍需在设备上拍摄。

> 历史：v1.0.0 已通过审核；2.6.5-1 曾按本文件下方模板提交（只提交 x86，arm 无真机不提交）。2.6.7-1 设置同步回归已由 2.6.7-2 取代；2.6.7-2 的包与校验值见 §1。
> 关联：[PRIVACY.md](PRIVACY.md)、[SECURITY.md](SECURITY.md)、[AUTHORIZED-DIRECTORIES.md](AUTHORIZED-DIRECTORIES.md)、[SETTINGS-PERSISTENCE.md](SETTINGS-PERSISTENCE.md)、[UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)、[VALIDATION.md](VALIDATION.md)

---

## 1. 包与版本

| 项 | 值 |
| --- | --- |
| 应用名（注册包名） | `opencode-fnos` |
| 显示名 | `Fncode for OpenCode` |
| 开发者（上游） | `Anomaly`（anomalyco/opencode） — https://github.com/anomalyco/opencode |
| 发布者（打包） | `Fncode`（lujih/fnos-opencode） — https://github.com/lujih/fnos-opencode |
| 本次版本 | **2.6.7-2**（设置跨地址同步回归修复，基于上游 OpenCode 2.6.7）；已签名并真机安装验证 |
| 平台 | 本轮仅提交 **x86**；arm 已有签名包并完成交叉校验，但无 ARM 真机，不提交 |
| 运行基线 | OpenCode **2.6.7**（x86 归档 `528ca8f3…` / 二进制 `e92f7128…`；arm64 归档 `0dfa90d9…` / 二进制 `1eeba81d…`；均与官方 GitHub 资产 digest 一致） |
| **签字包（本次提交）** | `sign-build/opencode-fnos-x86-v2.6.7-2-oc-2.6.7-signed.fpk`：**132,061,342 B**，SHA256 `cf47877ec54c846022c71d546e73c2f317f07dfc53af5c9a23304ee29978a50d`（通过 `verify-fpk --require-signature`，真机安装验证）；arm 签名包 131,234,696 B `47fdf2a0…` 本轮不提交（无 ARM 真机）。本次 Release 按决定只提供 unsigned 测试包 |
| unsigned 包 | `dist/opencode-fnos-x86-v2.6.7-2-oc-2.6.7-unsigned.fpk`：**132,057,765 B**，SHA256 `8db814742f05792b7e5b456330c674d22b88c76e3d13b948289aecd25b7717a8`<br>`dist/opencode-fnos-arm-v2.6.7-2-oc-2.6.7-unsigned.fpk`：**131,228,217 B**，SHA256 `51acaac06698eec7eb79fe6422d359651477fc2df626b1eda81e8e2ded9b1e28` |
| 依赖 | `nodejs_v24`（网关）；git/python 为可选自适应，不声明依赖 |
| 上游一致性 | 上游二进制/内置 Rune UI 未修改；按架构分别校验归档与二进制；包内无 `server/ui`；运行时配置仅用上游支持项（`update:"disable"` + `experimental.session_asset`）；2.6.3+ 原生同源凭据（旧 shim 已移除） |
| 浏览器要求 | 上游 2.6.4+ 使用标准 async WebAssembly，**不再要求 JSPI**；最低 **Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iPhone/iPad 需 iOS 17.4+）** |

**上传步骤**：开发者中心 → 应用 `opencode-fnos` → 上传 `x86` 的 v2.6.7-2 签名包 → 等待解析（确认版本 2.6.7-2、platform=x86、签名通过）。**arm 包本轮不提交**（已签名并通过校验，但无 ARM 真机）。

签名已完成（2026-12-23）；如需重新签名（Root 终端；默认签两个架构）：

```bash
bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
# 或只签一个架构：bash sign-build/sign.sh /root/developer.key arm
```

---

## 2. 表单字段

| 字段 | 填写内容 |
| --- | --- |
| 应用名称 | `Fncode for OpenCode` |
| 版本号 | `2.6.7-2` |
| 上架类型 | 更新版本 |
| 开发者 / 发布者 | 开发者：`Anomaly`（https://github.com/anomalyco/opencode）；发布者：`Fncode`（https://github.com/lujih/fnos-opencode）；与 manifest `maintainer`/`maintainer_url`/`distributor`/`distributor_url` 一致 |
| 平台 | 本轮仅 `x86`（arm 已构建，无 ARM 真机不提交） |
| fpk 文件 | 本地签名的 v2.6.7-2 x86 包：`sign-build/opencode-fnos-x86-v2.6.7-2-oc-2.6.7-signed.fpk`（Release 仅 unsigned 测试包） |
| 更新说明 | `2.6.7-2：修复设置跨地址同步（适配层写接口来源校验兼容上游 no-referrer 页面）；包含 OpenCode 2.6.7 上游同步（启动与前端包加载性能优化、插件与终端修复、上游 UI 引擎修复）与 2.6.6-2 网关同源修复；x86/ARM64 分架构包。` |

### 备注（建议）

```
社区维护的 fnOS 原生 OpenCode 打包版（非官方）。
开发者（上游）：https://github.com/anomalyco/opencode ；发布者：https://github.com/lujih/fnos-opencode 。
2.6.7-2：修复设置跨地址同步（适配层写接口校验 x-fnos-adapter 头，兼容上游 no-referrer 页面）；同步上游 OpenCode 2.6.7（启动与前端包加载性能优化、插件与终端修复、上游 UI 引擎修复）；保留 2.6.6-2 的统一网关 POST 同源判定修复与 2.6.5-1 安全加固。2.6.4 起 Web UI 支持标准 async WebAssembly，最低 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI。
修复同源反向代理/SSO 会话过期后卡在“连接服务器”；Web 粘贴不再依赖 clipboard-read；新增可配置快捷键/项目侧栏操作/全宽预览等。
保留：2.6.3 的 Rune 运行时崩溃修复、上游原生同源凭据、experimental.session_asset 默认启用（会话媒体）、设置跨地址自动同步。
继续一包一版（每次上游同步发布新 FPK）。
统一网关接入、仅监听 127.0.0.1、无公网端口、非 root、权限遵循 OpenCode 原生模型。
应用免费，不含模型服务：用户需自备 Key，费用由服务商收取。
审核验证无需 Key：应用启动、统一网关访问、界面加载、应用设置、授权目录、诊断页、设置同步、会话媒体 API（200）；AI 对话需自备 Key。
浏览器最低要求：Chrome/Edge 114+、Firefox 112+、Safari 17.4+、iOS 17.4+。
```

---

## 3. 商店文案

### 应用介绍（manifest desc，包内已生效）

> 应用免费；不含模型服务，需自备模型 API Key，模型费用由第三方模型服务商收取，本应用不代收任何费用。
> 社区维护的 fnOS 原生 OpenCode 打包版：在 NAS 上运行 AI 编码代理，通过统一网关访问 Web 界面（支持 x86 与 ARM64，按设备架构分别安装）。
> 说明：1）非官方应用，与 Anomaly 无隶属或背书关系；OpenCode 商标归 Anomaly 所有；2）AI 会按授权执行命令、读写文件，并可能把相关内容发送给你配置的模型服务商；3）需要外网访问模型服务；默认仅监听本机、通过统一网关访问；权限遵循 OpenCode 原生模型。

> 商店详情页/客服说明建议补充：2.6.7-2 沿用 2.6.4 起的浏览器最低要求 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（无需 JSPI）；旧浏览器不兼容仍会显示上游提示。x86 与 ARM 设备请下载/安装对应架构。

### 本次更新说明（manifest changelog）

> 2.6.7-2：修复设置跨地址同步（适配层写接口校验 x-fnos-adapter 头，兼容上游 no-referrer 页面）；包含 OpenCode 2.6.7 上游同步（启动与前端包加载性能优化、精简 Web 包体、插件与终端修复、上游 UI 引擎修复）；保留 2.6.6-2 的统一网关 POST 同源判定修复与 2.6.5-1 安全加固、设置跨地址同步、session_asset 默认启用与上游原生同源凭据；x86/ARM64 分架构包。

### 非官方声明与费用声明

- 非官方声明落点：manifest desc、商店介绍（同 desc）、仓库 README、审核说明、表单备注；
- 费用声明：desc 第一句已写明免费/不含模型服务/需自备 Key/第三方收费；
- 名称不以「飞牛」开头；显示名 `Fncode for OpenCode`。

---

## 4. 审核说明（≤500 字，直接复制）

### 4.1 完整版（2.6.7-2，493 字符含换行；另见 [REVIEW-STATEMENT-2.6.7-2.md](REVIEW-STATEMENT-2.6.7-2.md)）

```
【应用】Fncode for OpenCode 是开源 OpenCode 的 fnOS 原生社区打包版（非官方，无隶属或背书关系）。通过统一网关提供 AI 编码代理 Web 界面：会话、终端、文件读写；非 root 运行、仅监听 127.0.0.1、仅管理员可访问，文件访问遵循 fnOS 授权目录与 ACL，上游代码与二进制未修改。
【本版更新】2.6.7-2：修复设置跨地址同步（写接口兼容上游 no-referrer 页面）；包含 OpenCode 2.6.7 上游同步（启动/加载性能、精简包体、插件/终端/UI 引擎修复）。
【验证】双架构构建/FPK 与 x86/arm 签名包校验通过；21 项网关测试、mock 与真实上游 Chromium 双 origin 恢复通过；x86 真机验证终端、消息、媒体、Service Worker、授权目录、中文文件名、设置同步与重启自启动正常；ARM 仅交叉校验（无 ARM 真机）。
【说明】应用免费、不含模型服务，需自备第三方模型 API Key；AI 仅在授权范围内执行命令与读写文件，并可能将内容发送给用户配置的模型服务商。
```

### 4.2 极简版（2.6.7-2）

```
【更新说明】2.6.7-2：修复设置跨地址同步（适配层写接口来源校验兼容上游 no-referrer 页面）；包含 OpenCode 2.6.7 上游同步（启动/前端加载性能、精简包体、插件与终端修复、上游 UI 引擎修复）。保留 2.6.6-2 统一网关 POST 同源判定修复与 2.6.5-1 安全加固；保留原生同源凭据、设置同步与 session_asset 默认启用。验证：21 项网关测试、mock/真实上游 Chromium 双 origin 回归、双架构构建/FPK 校验、x86/arm 签名包校验均通过；x86 真机安装验证设置同步正常；ARM 仅交叉校验。安全：非 root、仅 127.0.0.1、统一网关、仅管理员；授权目录/ACL；上游未改。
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
| 3 | platform 与提交前自测一致 | 本轮提交 x86 包 `platform=x86`（2.6.7-2 已真机验证）；arm 包 `platform=arm` 已签名/交叉校验，但**无 ARM 真机，本轮不提交**；manifest 与包内 `UPSTREAM-INFO.json` 一致 |
| 4 | 文件读写路径安全 | 网关路径解码+normalize+拒绝 `..`、转发前 percent-encode；OpenCode 原生权限（敏感操作确认）+ fnOS 授权目录/ACL；`docs/AUTHORIZED-DIRECTORIES.md` |
| 5 | 付费内容首行声明 | desc 第一句：免费/不含模型服务/需自备 Key/第三方收费；表单备注与审核说明同步 |
| 6 | 版本号三段式 + 更新升版 | manifest `version = 2.6.7-2`（基线段 = OpenCode 2.6.7），`dev-check.sh`/`verify-fpk.sh` 强制基线段一致；替换 2.6.7-1 |
| 7 | 名称不得以「飞牛」开头 | 显示名 `Fncode for OpenCode`；非官方声明五处 |
| 非 7 条 | 介绍/截图/更新说明一致；依赖/配置错误可预期；签名包真机复验；只暴露必要能力 | 截图**待**用最终 v2.6.7-2 签名包在真机拍摄（见 [STATUS.md](STATUS.md)；勿把待办当已完成）；浏览器最低要求与新兼容性说明已更新；未配 Key 时 UI 正常且不请求模型；网关仅暴露反代路径与管理员本地接口；会话资产 API 经统一网关鉴权；ARM 包需 ARM 设备验证 |

---

## 6. 商店截图清单（需真机拍摄，≥4 张）

| # | 场景 | 要求 |
| --- | --- | --- |
| 1 | 应用首屏/首页（Rune UI） | 可见 Fncode for OpenCode 新界面与统一网关地址；截全屏 |
| 2 | 会话对话 | 显示模型名与流式回复；**不得出现 API Key、密码、个人目录/隐私内容** |
| 3 | 终端或文件树 | 展示 PTY/项目文件能力；路径用示例目录（如 workspace），不要暴露个人路径 |
| 4 | 应用设置（授权目录） | 展示授权目录与说明（端口/模型不在向导中）；目录名可打码 |
| 附 | 应用详情页截图 | 应用中心 → 本应用详情页（应用名/版本 2.6.7-2/平台可见） |

> **本地预渲染（2026-12-23，`docs/store-assets/`）**：用同一上游 2.6.7 UI（隔离网关 + 演示项目「门店库存日报」，简体中文界面）在 Chromium 1255 无头渲染，可作为构图参考，**不能替代真机截图**：
> `home-zh.png`（首屏）、`session-conversation.png` / `session-shell-expanded.png`（会话与 Shell）、`settings-zh.png`（应用内偏好设置）、`projects-sidebar.png`（项目/会话列表）。
> 说明：演示项目路径为临时 workspace 路径（非个人目录）；清单第 4 项「授权目录设置页」与「应用详情页」必须在真机应用中心拍摄。

> 截图**必须**用最终 v2.6.7-2 签名包在真机拍摄（旧版本存在已知问题或已过时，勿用旧包）；当前为待办。ARM 版如需商店截图，请在 ARM 真机用 arm 包拍摄。

---

## 7. 提交流程

1. ✅ 维护者已生成 x86 与 arm 两个 v2.6.7-2 签名包并各自通过 `verify-fpk.sh --require-signature`（2026-12-26），并已真机安装验证；
2. 开发者中心 → 应用 `opencode-fnos` → 上传 v2.6.7-2 x86 签名包（本轮仅 x86；arm 无真机不提交）→ 等待解析（确认版本 2.6.7-2、platform、签名通过）；
3. 更新商店截图与更新说明；旧版本如已上传/发布，标记被 2.6.7-2 替代；
4. 粘贴审核说明（§4.1 或 §4.2）→ 提交审核；
5. 审核通过 → 待发布 → **发布上线**；
6. 上线后真机复验（x86）：升级、浏览器兼容（含旧手机浏览器）、界面加载、API/WS、终端、多地址设置同步、会话媒体、同源反代会话过期修复、旧设置迁移、授权目录、中文文件；ARM 设备复验安装与启动/核心流程。

---

## 8. 后续更新节奏

- 商店只跟里程碑（4–8 周/版或上游基线变化），不跟上游每周版本；
- 继续一包一版（2026-12-20 评估启动器方案后决定暂不实施）；
- 每次更新：改 manifest `version`/changelog → `dev-check` → `fetch-upstream.sh`/`build-fpk.sh --arch all` → 签名 → 上传解析 → 审核；
- 上游 baseline 变更按变更级别更新 baseline（`docs/upstream-baseline.json` 分架构）、`BASELINE`、desc/changelog；
- 更新后清理旧包：`scripts/clean.sh`。
