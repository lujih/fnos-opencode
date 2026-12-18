# 设置持久化与自动同步（v2.0.2 / OpenCode 2.6.1）

## 1. 结论

OpenCode 的设置分两层，现在都已持久化：

| 层 | 存什么 | 存储位置 | 换网络/地址 | 清浏览器数据 | 升级/重启 |
| --- | --- | --- | --- | --- | --- |
| **服务端** | Provider/API Key、会话、项目/工作区、工具输出 | `TRIM_PKGVAR/data/opencode/`（SQLite/文件） | 保留 | 保留 | 保留 |
| **界面设置** | 主题、布局、语言、模型选择/收藏、权限偏好等 | 浏览器 `localStorage`（`opencode.global.dat:*` 等）+ NAS 快照 `PKGVAR/settings/ui-<uid>.json` | **自动恢复** | **自动恢复** | 保留 |
| 窗口/标签页状态 | 打开的标签、侧栏、最近路由等 | `opencode.window.browser.<hash>.dat` / `tabs.live`（按服务器 origin 哈希） | 不迁移（上游按 origin/窗口隔离） | 重置 | 上游自身行为 |
| 草稿/预览 | 输入草稿、预览缓存等文档 | 浏览器 IndexedDB（`opencode-rune-storage`） | 不迁移 | 重置 | 上游自身行为 |
| fnOS 系统 | 授权目录 | 系统 ACL/应用设置 | 保留 | 保留 | 系统管理 |

> v2.0.2（OpenCode 2.6.1）继续自动同步**全局界面偏好**；Provider 密钥/会话/工作区在服务端，始终保留。
> **2.0.1 已知问题**：fnOS 网关将 Host 改写为不带端口（nginx `Host $host`），旧同源校验误将设置保存当作跨站请求拒绝（403），导致设置只留在浏览器本地、不同访问地址“各管各的”。**2.0.2 已修复**（见 §2 写入与校验、§4 排障）。

## 2. 2.6.1 的界面存储与自动同步

OpenCode 2.6.1 的 Web UI 改为 Rune（内置在二进制中）。它仍使用 `localStorage` 保存界面状态，但命名与内容相对 2.5.1 有变化：

- `opencode.global.dat:*`：全局 UI 偏好，如 `settings.v3`、`rune.settings`、`layout`、`theme`、`language`、`navigation.groups`、`sidebar.*`、`model`、`session.preferences` 等；
- `opencode.settings:*`：应用/窗口管理、引导完成、迁移标记等；
- `opencode.window.browser.<fnv1a64>.dat:*`、`opencode.tabs.live.<hash>`：按**服务器 URL（含 origin）哈希**隔离的窗口标签页/侧栏/最近路由；`<hash>` 例如 `eb6c76825188fe99`、`79520d26dd52b3c1`；
- IndexedDB `opencode-rune-storage`：文档/草稿/预览等（不参与 localStorage 同步）。

**同步工作方式（网关适配层，不改上游文件）**：

1. 浏览器打开 `/app/opencode-fnos/...` → 网关反代上游 `opencode serve`；上游返回 HTML 后，网关在响应中插入
   `<script src="/app/opencode-fnos/__gateway/ui-settings-bootstrap.js"></script>`（先于 `boot.js` 执行；上游 HTML 无显式 `<head>` 时插在 `<html …>` 之后）；
2. 该脚本先启用**同源凭据 shim**（2.0.1）：上游 2.6.1 Rune UI 的同源 API `fetch` 默认 `credentials: "omit"`，而 fnOS 统一网关凭 NAS 会话 Cookie 注入 `X-Trim-*`；shim 只对同源请求强制 `credentials: "same-origin"`（跨源不变），随后引导脚本把 NAS 上当前用户（按 `X-Trim-Userid` 隔离）的快照写入 `localStorage`，随后 `boot.js` 直接读到用户设置（首帧即暗色/布局生效，无闪烁）；
3. 运行中每秒检查 `localStorage` 变化，并在 `pagehide`/页面隐藏时用 fetch keepalive 补写；变化通过 `PUT /__gateway/ui-settings`（带 `X-Fnos-Adapter: ui-sync`）自动保存到 NAS；2.0.2 的网关注入脚本还会发送同源头，网关接受 `Sec-Fetch-Site: same-origin`、适配器头或 Origin/Referer 同源校验，避免因 fnOS 网关改写 Host 而误拒保存；
4. 换网络/地址、清浏览器站点数据、换设备：下次打开自动恢复；
5. 冲突/保护：服务端**合并写入**；本地存储为空或只被清空时，不用空值覆盖 NAS 非空快照；离线本地修改标 `dirty` 并记录 `dirtyAt`；下次打开若 NAS 快照的 `savedAt` 晚于 `dirtyAt`，以较新的 NAS 快照为准（修复旧版多地址遗留 dirty 标记互覆盖），否则保留本地改动并上传；
6. 2.5.1 → 2.6.x 迁移：NAS 旧快照里可能只有裸 `settings.v3`。引导脚本先恢复它；上游 2.6.x 在打开时检测到裸 `settings.v3` 且缺少 `opencode.global.dat:settings.v3`，会将其迁移到新键；同步桥随后把新键合并回 NAS（已实测）。旧裸键保留用于兼容/回滚。

## 3. 同步范围（2.6.1 更新）

**同步**：
- 裸 `settings.v*`（2.5.1 旧键，兼容迁移）；
- `opencode-color-scheme`（旧主题键，`boot.js` 仍读取）；
- `opencode.global.dat:*` 下的 UI 偏好（未在排除列表中的全部键），包括 `settings.v3`、`rune.settings`、`layout`、`theme`、`language`、`navigation.groups`、`sidebar.*`、`model` 等。

**不同步（明确排除）**：
- `opencode.global.dat:server`（服务器连接信息/凭据风险）、`home.servers`、`prompt-history.v1`（提示历史）、`tips.queue`、`plugin.*`、`command.catalog.*`、`rune.launch.*`（启动/最近路径）；
- 所有 `opencode.settings:*`（窗口列表、上次窗口、引导/迁移标记）；
- 所有 `opencode.window.*`、`opencode.tabs.live.*`（窗口/标签/侧栏/路由状态，按 origin 哈希隔离，且可能含会话 ID）；
- IndexedDB 文档/草稿/预览（草稿内容可能含敏感输入）；
- `opencode-rune.signin`、`opencode-rune.session-token` 等登录凭据键（引导脚本不采集这些键）。

大小上限：单用户快照 1MB；仅管理员可读写；服务端文件权限 0600、合并写入、原子替换；日志不打印设置值。

## 4. 边界与限制

- **不改上游一行代码/二进制/UI 文件**：上游 UI 由二进制内置提供；注入只发生在网关返回的 HTML 响应时（例外见 [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)）；
- **不跨 origin 同步窗口/标签页/路由**：2.6.1 的 `opencode.window.browser.<hash>.dat` 哈希基于服务器地址，换 origin 后上游自身就使用新的命名空间；这是上游行为，本项目仅保留其默认语义；
- 已打开的其他地址页面不会实时热更新；重新打开/刷新即恢复；
- 多个设备同时改全局设置时，后保存者覆盖；
- 同步不会删除 NAS 快照中的键（合并写入），除非管理员手动删除快照文件；
- Provider/API Key、会话、项目等本来就在服务端，不参与此同步；
- fnOS 仍建议固定使用一个访问地址；手动备份/迁移页保留：`.../app/opencode-fnos/__gateway/settings-backup`（管理员）。

## 5. 排障

管理员访问 `.../__gateway/diagnostics`，`settingsSync` 字段显示当前用户快照的 `savedAt/keys/bytes`；页面内可查看 `window.__FNOS_UI_SYNC__`（applied、uid、collect、meta）。

| 现象 | 排查 |
| --- | --- |
| 换地址后主题/布局/偏好未恢复（两个网址各管各的） | **2.0.1 已知问题**：保存被网关同源校验误拒（403），快照从未写入；升级 **2.0.2** 后先在你要保留设置的那个地址打开应用并等待 2–3 秒，再打开另一个地址。若仍有问题，查看 gateway.log 是否有 `cross-origin ui-settings rejected` 及 origin/host/site/adapter 字段（2.0.2 起会记录），并确认 diagnostics 的 `settingsSync` 有键 |
| 换地址后主题/布局未恢复（其他原因） | 先在原地址确认有修改且等待 >1.5s；查看 diagnostics 快照是否含 `opencode.global.dat:theme` 等键；确认两个地址都通过同一网关用户（`X-Trim-Userid`）访问 |
| 浏览器显示「Update your browser」/空白 | 上游 Rune Web UI 需要 JSPI：升级 Chrome/Edge 137+、Firefox 153+、Safari 27+（iOS 27+）；与应用设置同步无关 |
| 显示「无法连接到 OpenCode … 没有响应」 | 2.0.0 在 fnOS 统一网关下的已知问题（同源 API fetch 未带 Cookie → 401/403）；升级 **2.0.1** 后由适配脚本同源凭据 shim 修复；若 2.0.1 仍出现，检查 fnOS 会话是否有效/网关是否注入 `X-Trim-Isadmin` **和 Cookie** |
| 只有标签页/侧栏未恢复 | 预期：`opencode.window.*` 不参与同步（见上） |
| 快照含旧 `settings.v3` 且新键缺失 | 打开应用后等待上游迁移与自动保存；或查看 diagnostics 的键数量变化 |
| 清浏览器数据后仍恢复 | 正常（NAS 快照生效）；若要彻底重置，停止应用并删除 `PKGVAR/settings/ui-<uid>.json` |

## 6. 手动备份/迁移页

`.../app/opencode-fnos/__gateway/settings-backup`（管理员）：显示当前 origin，导出/导入 `opencode.*` 与 `settings.v3`。v2.0.0 起自动同步已覆盖大多数场景；本页保留用于排障或跨设备手动迁移。备份可能含服务器连接信息，请勿公开分享。

## 7. 旧版（2.5.1 / v1.0.20 及更早）说明

- 旧版 Web UI 为官方 Vite 静态构建（`--base=/app/opencode-fnos/`），本项目网关曾在 HTML 中注入同样的同步脚本；2.6.1 改为上游内置 Rune UI 后，同步桥保留并以响应注入方式适配；
- 旧版快照中的 `settings.v3`（裸键）和 `opencode.global.dat:*` 继续被读取/恢复；上游迁移逻辑负责 2.5.1 → 2.6.x 的窗口标签迁移（`opencode.window.browser.dat` → 哈希命名空间，仅在同 origin 内由上游执行）。
