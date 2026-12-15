# 隐私与数据流说明（v1.0.20）

## 1. 数据流（默认行为）

| 方向 | 内容 | 目标 | 可控性 |
| --- | --- | --- | --- |
| 出站（必需） | 用户提示词、被读取的文件/代码片段、工具结果 | **用户自己配置的模型服务商**（可能位于境外） | 由用户选择 provider/baseURL；不配置则不发生请求 |
| 出站（目录） | 模型能力目录请求 | models.dev（上游默认） | 可通过 `OPENCODE_DISABLE_MODELS_FETCH=1` 或私有镜像关闭 |
| 出站（更新） | 版本检查/自更新 | 上游 | **已禁用**：`OPENCODE_DISABLE_AUTOUPDATE=1` + 配置 `update:"disable"` |
| 出站（可选） | 插件/MCP 下载、OAuth、Console 登录 | 用户自行触发的第三方 | 默认不预装、不登录 |
| 出站（设置同步） | **仅 NAS 本机**：浏览器 ↔ 网关设置快照接口 | `PKGVAR/settings/ui-<uid>.json` | 不发送到外部；仅管理员；无第三方 |
| 本地存储 | 会话/凭据 SQLite、日志、工作区、缓存、设置快照 | `TRIM_PKGVAR`（/vol1/@appdata/opencode-fnos） | 卸载 keep 保留 / remove 删除 |
| 本地配置 | 服务密码、端口（`settings.env`） | `TRIM_PKGETC`（/vol1/@appconf/opencode-fnos） | 卸载删除（重装重新生成密码） |
| 用户目录 | 授权目录内容 | 仅 AI 按原生权限读取；不入应用数据目录 | 由 fnOS 授权目录模型控制 |

## 2. 界面设置自动同步（v1.0.19+）

- OpenCode 的界面设置（主题、布局、语言、模型选择/收藏、权限偏好等）保存在浏览器 `localStorage`；
- 为使换网络/地址/清缓存后不丢，网关在页面启动前注入同源适配脚本，从 `PKGVAR/settings/ui-<uid>.json` 恢复快照，并在变化时回写；
- **不同步**：`opencode.global.dat:server`（服务器连接，可能含连接凭据）、`opencode.workspace.*`、`opencode.draft.*`（工作区/草稿数据）、插件/命令目录缓存；
- **不包含**：Provider/API Key、会话、项目、工具输出、文件内容——这些只存在 OpenCode 服务端数据目录（`PKGVAR`）或用户授权目录；
- 快照仅存本机 NAS，按 fnOS 用户 ID 隔离，权限 0600；不发送给任何第三方；
- 手动备份页（`.../__gateway/settings-backup`）导出的 JSON 可能包含服务器连接信息，请勿公开分享。

## 3. 我们的构建

- **不包含第一方遥测/统计代码**：构建未启用 Sentry DSN，未接入 opencode.ai Console 采集；上游代码中的 Sentry 仅在构建时配置 DSN 才生效；
- 仅保留上游功能所需的 provider 请求与 models.dev 目录请求（后者可关）；
- 服务只监听 `127.0.0.1`，通过 fnOS 统一网关访问；不开放公网端口；
- 本应用未修改 OpenCode 源码/二进制/UI 文件；仅网关响应注入设置同步适配脚本（见 [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)）。

## 4. 本地数据生命周期

| 数据 | 位置 | 卸载 keep | 卸载 remove |
| --- | --- | --- | --- |
| 会话 DB + WAL/SHM、repos、日志、缓存、私有 workspace | `TRIM_PKGVAR` | 保留（含模型凭据） | 删除 |
| 界面设置快照 | `TRIM_PKGVAR/settings/ui-<uid>.json` | 保留 | 删除 |
| 服务密码、端口设置 | `TRIM_PKGETC` | 删除（重装重新生成） | 删除 |
| 模型凭据（Provider/API Key） | OpenCode 原生存储（`TRIM_PKGVAR` 内，0600） | 按卸载数据选项 | 删除 |
| 用户授权目录 | 用户自己的 `/vol*` | 不触碰 | 不触碰 |

## 5. 对外隐私声明（可直接用于商店/审核说明）

> 本应用为社区维护的非官方 fnOS 打包版。应用本身不收集、不上传用户数据；当你使用 AI 功能时，你输入的提示词、选择的文件内容与工具输出会发送给你自行配置的模型服务商，其处理与留存遵循该服务商的隐私政策。应用在 NAS 上本地保存会话、配置、日志与界面设置快照（位置见上表），卸载时可选择保留或删除。应用不包含第一方遥测，不开放公网端口，默认仅管理员可用。

## 6. 风险提示

- AI 的敏感操作（命令执行、联网等）由 OpenCode 原生权限模型请求确认，请逐次确认；
- 授权目录内容可能被模型服务商接收，请勿授权含敏感凭据的目录；
- 模型服务商可能按量计费，费用由其收取，与本应用无关；
- 界面设置同步会包含权限偏好（如自动批准开关）；请在换设备/共享浏览器场景下确认该设置符合预期。
