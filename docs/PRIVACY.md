# 隐私与数据流说明（v2.0.3 / OpenCode 2.6.1）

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

## 2. 界面设置自动同步（v1.0.19+，2.0.1 适配 2.6.1）

- OpenCode 2.6.1 的界面设置（主题、布局、语言、模型选择/收藏、权限偏好等）保存在浏览器 `localStorage`（`opencode.global.dat:*` 等）；窗口/标签/路由状态按服务器 origin 哈希存于 `opencode.window.browser.<hash>.dat`、`tabs.live`；文档/草稿/预览存于浏览器 IndexedDB（`opencode-rune-storage`）；
- 为使换网络/地址/清缓存后不丢全局界面设置，网关在**代理返回的 HTML 响应**中注入同源适配脚本，从 `PKGVAR/settings/ui-<uid>.json` 恢复快照，并在变化时回写；
- **同步**：`settings.v*`（含 2.5.1 旧裸键）、`opencode-color-scheme`、`opencode.global.dat:*`（排除下列敏感/历史项）；
- **不同步**：`opencode.global.dat:server`（服务器连接）、`home.servers`、`prompt-history.v1`（提示历史）、`tips.queue`、`plugin.*`、`command.catalog.*`、`rune.launch.*`（最近启动/路径）；`opencode.settings:*`（窗口/引导/迁移标记）；`opencode.window.*`、`opencode.tabs.live.*`（窗口/标签/侧栏/路由状态）；IndexedDB 文档/草稿/预览；登录凭据键（`opencode-rune.*`）；
- **不包含**：Provider/API Key、会话、项目、工具输出、文件内容——这些只存在 OpenCode 服务端数据目录（`PKGVAR`）或用户授权目录；
- 快照仅存本机 NAS，按 fnOS 用户 ID 隔离，权限 0600；不发送给任何第三方；
- 2.6.1 的 UI 由上游二进制内置提供；本应用未修改上游源码/二进制/UI 文件，仅在网关返回的 HTML 响应中注入设置同步脚本与同源凭据 shim（2.0.1）。后者仅对同源请求强制携带 fnOS 会话 Cookie（浏览器同源策略下原本就会向同源发送 Cookie），不向第三方发送 Cookie，也不读取/转发 Cookie 值；
- 手动备份页（`.../__gateway/settings-backup`）导出的 JSON 可能包含服务器连接信息，请勿公开分享。

## 2.1 会话媒体索引（2.0.3）

- 2.0.3 起通过上游配置默认启用 `experimental.session_asset`（OpenCode 2.6.1 的实验性会话资产索引）；
- 该功能会在服务端（本机 `TRIM_PKGVAR` 内）记录会话中出现的图片、视频、音频、文档引用，以便会话媒体面板/时间线展示；**不上传到第三方**（内容仍在你的 NAS 与用户授权目录中；模型请求仍只由你发起的对话发送）；
- 媒体内容经 OpenCode 原生 API（经统一网关鉴权）读取；索引与内容随卸载数据选项保留/删除；
- 若不需要该实验功能，可反馈维护者评估提供关闭选项；当前打包默认开启以修复会话媒体面板。

## 3. 我们的构建

- **不包含第一方遥测/统计代码**：构建未启用 Sentry DSN，未接入 opencode.ai Console 采集；上游代码中的 Sentry 仅在构建时配置 DSN 才生效；
- 仅保留上游功能所需的 provider 请求与 models.dev 目录请求（后者可关）；
- 服务只监听 `127.0.0.1`，通过 fnOS 统一网关访问；不开放公网端口；
- 2.6.1 起 Web UI（Rune）内置于上游二进制并由 `opencode serve` 直接提供；本项目不再打包静态 UI，未修改 OpenCode 源码/二进制/UI 文件；仅网关 HTML 响应注入设置同步适配脚本（见 [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)）。

## 4. 本地数据生命周期

| 数据 | 位置 | 卸载 keep | 卸载 remove |
| --- | --- | --- | --- |
| 会话 DB + WAL/SHM、repos、日志、缓存、私有 workspace | `TRIM_PKGVAR` | 保留（含模型凭据） | 删除 |
| 界面设置快照（仅全局 UI 偏好） | `TRIM_PKGVAR/settings/ui-<uid>.json` | 保留 | 删除 |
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
