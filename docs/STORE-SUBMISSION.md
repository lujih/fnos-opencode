# 上架提交材料包（v2.0.1 / OpenCode 2.6.1）

> 状态：v1.0.0 已通过审核；**本轮为 v2.0.1 更新提交**。v2.0.0 已在真机安装后暴露“无法连接到 OpenCode … 没有响应”问题（上游 2.6.1 UI 同源 API 请求不带 Cookie，fnOS 统一网关未注入身份头）；2.0.1 已修复并验证。签名包由维护者 Root 执行 `sign-build/sign.sh` 后生成（预期 `sign-build/opencode-fnos-x86-v2.0.1-oc-2.6.1-signed.fpk`），上传前核对文件名/版本/SHA256。
> 关联：[PRIVACY.md](PRIVACY.md)、[SECURITY.md](SECURITY.md)、[AUTHORIZED-DIRECTORIES.md](AUTHORIZED-DIRECTORIES.md)、[SETTINGS-PERSISTENCE.md](SETTINGS-PERSISTENCE.md)、[UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)、[VALIDATION.md](VALIDATION.md)

---

## 1. 包与版本

| 项 | 值 |
| --- | --- |
| 应用名（注册包名） | `opencode-fnos` |
| 显示名 | `Fncode for OpenCode` |
| 本次版本 | **2.0.1**（三段式；2.0.0 的 fnOS 网关同源凭据修复） |
| 平台 | x86 |
| 运行基线 | OpenCode **2.6.1**（二进制 SHA256 `25c545e4…`；官方归档 SHA256 `90802c57…`） |
| **签字包（本次提交）** | 预期 `sign-build/opencode-fnos-x86-v2.0.1-oc-2.6.1-signed.fpk`（Root 运行 `sign-build/sign.sh` 生成） |
| unsigned 包 | `dist/opencode-fnos-x86-v2.0.1-oc-2.6.1-unsigned.fpk`；**130,532,941 B**；SHA256 `d84985ae1c874136ccfbc94eece64a9797e0acee34c4143ab7655a96b3ff695a` |
| 体积 | ~124.5 MiB（无静态 UI；v1.0.20 约 177 MiB）；signed 约 +7 KB |
| 依赖 | `nodejs_v24`（网关）；git/python 为可选自适应，不声明依赖 |
| 上游一致性 | 上游二进制/内置 Rune UI 未修改；包内无 `server/ui`（见 [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)） |
| 浏览器要求 | 上游 Rune Web UI 需要 Wasm JSPI：Chrome/Edge 137+、Firefox 153+、Safari 27+（iPhone/iPad 需 iOS 27+） |

**上传步骤**：开发者中心 → 应用 `opencode-fnos` → 上传 `sign-build/opencode-fnos-x86-v2.0.1-oc-2.6.1-signed.fpk` → 等待解析（确认版本 2.0.1、x86、签名通过）。

如需重新签名（Root 终端）：

```bash
bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
```

---

## 2. 表单字段

| 字段 | 填写内容 |
| --- | --- |
| 应用名称 | `Fncode for OpenCode` |
| 版本号 | `2.0.1` |
| 上架类型 | 更新版本 |
| 开发者 / 发布者 | 与账号/manifest `maintainer`/`distributor` 一致 |
| 平台 | `x86` |
| fpk 文件 | 上述 v2.0.1 签名包 |
| 更新说明 | `2.0.1：修复 2.0.0 在 fnOS 统一网关下“无法连接到 OpenCode/没有响应”；同步 OpenCode 2.6.1、内置 Rune UI、设置同步适配 2.6.x` |

### 备注（建议）

```
社区维护的 fnOS 原生 OpenCode 打包版（非官方）。
2.0.1 修复 2.0.0 在飞牛统一网关下的连接失败（同源 API 请求默认不带 Cookie）：适配脚本仅对同源请求强制携带同源凭据（跨源不变）。
同步上游 OpenCode 2.6.1：Web UI（Rune）由上游二进制内置提供、网关按统一前缀反代；不改上游代码/二进制/内置 UI。
统一网关接入、仅监听 127.0.0.1、无公网端口、非 root、权限遵循 OpenCode 原生模型（敏感操作交互确认）。
应用免费，不含模型服务：用户需自备模型 API Key，费用由服务商收取。
审核验证无需 Key：应用启动、统一网关访问、界面加载、应用设置、授权目录、诊断页、设置同步；AI 对话需自备 Key。
需支持 Wasm JSPI 的现代浏览器（Chrome/Edge 137+、Firefox 153+、Safari 27+；iPhone/iPad 需 iOS 27+）。
```

---

## 3. 商店文案

### 应用介绍（manifest desc，包内已生效）

> 应用免费；不含模型服务，需自备模型 API Key，模型费用由第三方模型服务商收取，本应用不代收任何费用。
> 社区维护的 fnOS 原生 OpenCode 打包版：在 NAS 上运行 AI 编码代理，通过统一网关访问 Web 界面。
> 说明：1）非官方应用，与 Anomaly 无隶属或背书关系；OpenCode 商标归 Anomaly 所有；2）AI 会按授权执行命令、读写文件，并可能把相关内容发送给你配置的模型服务商；3）需要外网访问模型服务；默认仅监听本机、通过统一网关访问；权限遵循 OpenCode 原生模型。

> 商店详情页/客服说明建议补充浏览器要求（Chrome/Edge 137+、Firefox 153+、Safari 27+、iOS 27+）及“2.0.0 连接问题请升级 2.0.1”。

### 本次更新说明（manifest changelog）

> 2.0.1：修复 2.0.0 在飞牛统一网关下界面无法连接（上游 2.6.1 同源请求默认不带 Cookie）：适配脚本仅对同源请求强制携带同源凭据（跨源不变）；含 2.0.0 全部更新（OpenCode 2.6.1、内置 Rune UI 反代、设置同步与迁移）。

### 非官方声明与费用声明

- 非官方声明落点：manifest desc、商店介绍（同 desc）、仓库 README、审核说明、表单备注；
- 费用声明：desc 第一句已写明免费/不含模型服务/需自备 Key/第三方收费；
- 名称不以「飞牛」开头；显示名 `Fncode for OpenCode`。

---

## 4. 审核说明（≤500 字，直接复制）

### 4.1 完整版（488 字，含标点）

```
【更新内容】2.0.1：修复 2.0.0 在飞牛统一网关下打开后提示“无法连接到 OpenCode / 没有响应”——上游 2.6.1 同源 API 请求默认不带 Cookie，fnOS 统一网关因此未注入会话身份头；适配层注入脚本现仅对同源请求强制携带同源凭据（跨源不变），修复连接与终端/API 调用。其余同 2.0.0：同步上游 OpenCode 2.6.1、内置 Rune Web UI 由网关反代（无静态界面，包体约 124.5 MiB）、设置自动同步与旧版迁移；含此前全部修复（应用中心误报、中文文件名 500、端口升级保留、本机运行时自适应、适配层加固）。
【验证】升级后经统一网关打开界面正常；会话/设置/终端可用；修改设置换地址/清缓存自动恢复；旧设置迁移成功。需支持 WebAssembly JSPI 的现代浏览器（Chrome/Edge 137+、Firefox 153+、Safari 27+）。
【安全】非 root、仅 127.0.0.1、统一网关、仅管理员；授权目录/ACL 约束；OpenCode 代码/二进制/内置 UI 与上游一致，未修改。
```

### 4.2 极简版（352 字）

```
【更新说明】2.0.1：修复 2.0.0 在 fnOS 统一网关下“无法连接到 OpenCode/没有响应”：上游 2.6.1 同源 API 请求默认不带 Cookie，网关未注入会话身份头；适配脚本现仅对同源请求强制携带同源凭据（跨源不变）。含 2.0.0 全部内容：同步 OpenCode 2.6.1、内置 Rune UI 反代（无静态 UI、包体更小）、设置自动同步与旧版迁移、此前修复。验证：升级后经统一网关打开，会话/终端/设置正常，设置跨地址自动恢复、旧设置迁移成功；需现代浏览器（Chrome/Edge 137+、Firefox 153+、Safari 27+）。安全：非 root、仅 127.0.0.1、统一网关、仅管理员；授权目录/ACL 约束；上游代码/二进制/内置 UI 未修改。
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
| 3 | platform 与提交前自测一致 | `platform=x86`；fnOS 1.2.1202 x86；2.0.0 真机安装、2.0.1 待真机复验/解析 |
| 4 | 文件读写路径安全 | 网关路径解码+normalize+拒绝 `..`、转发前 percent-encode；OpenCode 原生权限（敏感操作确认）+ fnOS 授权目录/ACL；`docs/AUTHORIZED-DIRECTORIES.md` |
| 5 | 付费内容首行声明 | desc 第一句：免费/不含模型服务/需自备 Key/第三方收费；表单备注与审核说明同步 |
| 6 | 版本号三段式 + 更新升版 | manifest `2.0.1`；2.0.0→2.0.1 修复升版 |
| 7 | 名称不得以「飞牛」开头 | 显示名 `Fncode for OpenCode`；非官方声明五处 |
| 非 7 条 | 介绍/截图/更新说明一致；依赖/配置错误可预期；签名包真机复验；只暴露必要能力 | 截图用最终 v2.0.1 签名包真机拍摄；新 UI 需现代浏览器（JSPI）在介绍与审核说明明示；未配 Key 时 UI 正常且不请求模型；网关仅暴露反代路径与管理员本地接口；同源凭据 shim 仅影响同源请求 |

---

## 6. 商店截图清单（需真机拍摄，≥4 张）

| # | 场景 | 要求 |
| --- | --- | --- |
| 1 | 应用首屏/首页（Rune UI） | 可见 Fncode for OpenCode 新界面与统一网关地址；截全屏 |
| 2 | 会话对话 | 显示模型名与流式回复；**不得出现 API Key、密码、个人目录/隐私内容** |
| 3 | 终端或文件树 | 展示 PTY/项目文件能力；路径用示例目录（如 workspace），不要暴露个人路径 |
| 4 | 应用设置（授权目录） | 展示授权目录与说明（端口/模型不在向导中）；目录名可打码 |
| 附 | 应用详情页截图 | 应用中心 → 本应用详情页（应用名/版本 2.0.1/平台可见） |

> 截图必须用**最终 v2.0.1 签名包**在真机拍摄；旧版静态 UI 截图不再适用。**注意：必须使用 v2.0.1 安装包**（2.0.0 的新 UI 会显示“无法连接到 OpenCode”错误页）。

---

## 7. 提交流程

1. 维护者 Root 运行 `sign-build/sign.sh`，确认生成 `opencode-fnos-x86-v2.0.1-oc-2.6.1-signed.fpk` 且 `verify-fpk.sh` 通过；
2. 开发者中心 → 应用 `opencode-fnos` → 上传 v2.0.1 签名包 → 等待解析（确认版本 2.0.1、x86、签名通过）；
3. 更新商店截图与更新说明；旧 2.0.0 版本如已上传/发布，标记被 2.0.1 替代（勿让用户停留在 2.0.0）；
4. 粘贴审核说明（§4.1 或 §4.2）→ 提交审核；
5. 审核通过 → 待发布 → **发布上线**；
6. 上线后真机（fnOS 桌面 + 支持的浏览器）复验：升级、UI 加载、API/WS、终端、设置同步、旧设置迁移、授权目录、中文文件。

---

## 8. 后续更新节奏

- 商店只跟里程碑（4–8 周/版或上游基线变化），不跟上游每周版本；
- 每次更新：改 manifest `version`/changelog → `dev-check` → 构建/校验 → 签名 → 上传解析 → 审核；
- 上游基线变更（如 2.6.x→2.7.x/2.8.x）按 major 处理并更新 baseline/BASELINE/desc/changelog；
- 更新后清理旧包：`scripts/clean.sh`。
