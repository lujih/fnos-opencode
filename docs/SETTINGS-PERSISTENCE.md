# 设置持久化说明（v1.0.19：自动同步）

## 1. 结论

OpenCode 的设置分两层，现在都已持久化：

| 层 | 存什么 | 存储位置 | 换网络/地址 | 清浏览器数据 | 升级/重启 |
| --- | --- | --- | --- | --- | --- |
| **服务端** | Provider/API Key、会话、项目/工作区、工具输出 | `TRIM_PKGVAR/data/opencode/`（SQLite/文件） | 保留 | 保留 | 保留 |
| **界面设置** | 主题、布局、语言、模型选择/收藏、权限偏好、标签等 | 浏览器 `localStorage` + NAS 快照 `PKGVAR/settings/ui-<uid>.json` | **自动恢复** | **自动恢复** | 保留 |
| fnOS 系统 | 授权目录 | 系统 ACL/应用设置 | 保留 | 保留 | 系统管理 |

> v1.0.19 起不需要手动导出/导入：打开应用时会自动从 NAS 恢复界面设置，改动会自动保存回 NAS。

## 2. 自动同步怎么工作

1. 你从任意网络/地址打开应用 → fnOS 网关返回 OpenCode 页面时，在 `<head>` 中加一个**同源适配脚本**（先于 OpenCode 自身脚本执行）；
2. 脚本把 NAS 上当前用户（按 `X-Trim-Userid` 隔离）的界面设置快照写入浏览器 `localStorage`；OpenCode 启动时直接读到你的设置 → 无闪烁、无感；
3. 运行中：适配脚本每秒检查 `localStorage` 变化，并在页面隐藏/关闭时补写；变化自动保存回 NAS（合并写入，不会因浏览器清空/配额驱逐而抹掉 NAS 快照）；
4. 换网络/地址、清浏览器站点数据、换设备：下次打开自动恢复；
5. 离线修改：本地标记 `dirty`，下次联网打开时优先保留并上传本地修改；
6. 冲突：单管理员场景按“最后修改为准”；多个标签页同源实时共享 localStorage。

## 3. 同步范围

**同步**：
- `settings.v3`（及未来 `settings.v*`）：主题、布局、语言、模型/Agent 选择、权限自动批准等；
- `opencode.global.dat:*` 中的 UI 偏好（模型选择/收藏、布局、语言、导航、项目图标等），自动包含未来新增的全局 UI 键。

**不同步**：
- `opencode.global.dat:server`（可能含服务器连接凭据，且与访问地址绑定）；
- `opencode.workspace.*`、`opencode.draft.*`（体积大、与具体工作区/草稿绑定）；
- `tips.queue`、`plugin.updater.seen`、`command.catalog.*` 等非设置缓存。

大小上限：单用户快照 1MB；服务端只接受管理员请求，写入采用合并 + 原子替换，文件权限 600。

## 4. 边界与限制

- **不改上游一行代码**：上游源码、二进制、OpenCode UI 文件（`index.html`/`_assets`）在磁盘上保持原样；注入只发生在网关返回 HTML 响应时（`UPSTREAM-INTEGRITY.md` 的例外 3）。`verify-upstream-integrity.sh` / `verify-fpk.sh` 会校验 UI 文件哈希、磁盘上的 `index.html` 不含注入标记。
- 已打开的其他地址页面不会实时热更新（本地存储按 origin 隔离）；重新打开/刷新即恢复。两个设备同时改设置时，后保存者覆盖。
- Provider/API Key、会话等本来就在服务端，不参与此同步；换地址不需要重新填 Key。
- 如要清空自动同步快照：停止应用后删除 `PKGVAR/settings/ui-<uid>.json`（或管理员在备份页导出后按需处理）。
- 备份/迁移页仍保留：`.../__gateway/settings-backup`（手动导出/导入，排障用）。

## 5. 诊断

管理员访问 `.../__gateway/diagnostics`，`settingsSync` 字段显示当前用户快照的 `savedAt/keys/bytes`；页面内可查看 `window.__FNOS_UI_SYNC__`（applied、uid、collect、meta）。

## 6. 关于“换网络恢复默认”的旧原因

- 上游 Web UI 的界面设置存在浏览器 localStorage，按 origin（协议+主机+端口）隔离；换地址会读到另一份存储。v1.0.19 自动同步解决。
- 旧版（≤1.0.17）升级时 `wizard_port` 默认值可能覆盖自定义端口（v1.0.18 已移除端口设置并保留端口）。
- 时间性丢失的旧原因还包括浏览器/WebView 清站点数据、localStorage 配额驱逐；自动同步后可从 NAS 快照恢复。
