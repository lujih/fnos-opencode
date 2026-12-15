# 更新日志（Changelog）

本项目遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)；上游基线为 OpenCode **2.5.1**。
完整技术细节见 `docs/` 与 git 历史；历史逐版本验证记录已合并到 [docs/VALIDATION.md](docs/VALIDATION.md)。

## [1.0.20] - 2026-12-15

### Fixed
- 修复升级向导提示占位符未解析（显示 `${upgrade.portAutoTip}` 字面量）：补齐 `[upgrade] portAutoTip`（中/英文）。
- 构建/签名新增 i18n 占位符校验（`scripts/dev-check.sh`），防止回归。

### Added
- 开源仓库整理：GitHub Actions CI/Release、Issue/PR 模板、贡献/安全/支持文档、CHANGELOG、第三方许可与通知。

## [1.0.19] - 2026-12-15

### Added
- **界面设置自动同步**：网关在页面启动前恢复 NAS 快照（`PKGVAR/settings/ui-<uid>.json`），运行时自动保存；换网络/地址、清缓存、换设备后自动恢复。
  - 同步 `settings.v*` 与非敏感 `opencode.global.dat:*`；排除 `server`/`workspace`/`draft` 等；
  - 服务端合并写入、空本地状态不覆盖 NAS 快照、离线 `dirty` 优先；管理员 + 同源写入；
  - 保留手动导出/导入页（`/__gateway/settings-backup`）。
- 设置同步桥仅通过网关响应注入脚本实现，上游源码/二进制/UI 文件未修改。

## [1.0.18] - 2026-12-15

### Fixed
- 移除向导端口项：端口自动管理（默认 4096，占用自动切换），并在安装/配置/升级/重装时保留已有端口，避免升级时被默认值覆盖。
- 新增“设置导出/导入”页，便于手动备份/跨地址迁移界面设置。

## [1.0.17] - 2026-12-13

### Changed
- 适配层审查优化：`/__gateway/health` 公开（管理接口仍需管理员）、重启/设置写接口同源校验、5MB 日志轮转、上游子进程环境脱敏、优雅关闭、诊断增强、启动就绪 60s、端口合法性校验、按 PGID 安全停止。
- 构建/签名增加上游一致性门禁：二进制 SHA256、UI index 哈希、无注入标记；包内写入 `server/UPSTREAM-INFO.json`。

## [1.0.16] - 2026-12-12

### Added
- 本机运行时自适应：若安装了 Git / Python 3.14 应用则优先使用，否则回退系统命令；不声明强依赖。

## [1.0.15] - 2026-12-12

### Fixed
- 修复中文/非 ASCII 文件名读取返回 500（网关转发前按路径段 percent-encode，HTTP/WebSocket 均修复）。

## [1.0.14] - 2026-12-12

### Fixed
- 修复应用中心“异常退出”误报：`status` 改为进程/socket 判定，不再依赖上游 HTTP 就绪状态。

## [1.0.13] - 2026-12-12

### Changed
- 移除 fnOS 向导/应用设置中的模型配置（Provider/API Key/baseURL/模型）；模型与 Provider 全部在应用内 OpenCode 原生设置中配置。

## [1.0.12] - 2026-12-12

### Changed
- 移除自定义“受限模式/标准模式”，权限完全回归 OpenCode 原生 allow/ask/deny 与界面确认；仅保留打包所需的自动更新禁用。

## [1.0.11] - 2026-12-12

### Changed
- 应用图标更新为 OpenCode 窗口 + fnOS 牛角融合的社区设计。

## [1.0.10] - 2026-12-12

### Fixed
- 修复设置保存后 fnOS 自动重启与 `config_callback` 自行重启竞争导致设置显示回默认的问题（移除 `config_callback` 重启）。

## [1.0.0] - 2026-12-11

### Added
- 首个正式版本：fnOS FPK（x86、非 root、统一网关、仅管理员）、OpenCode 2.5.1 原生能力、授权目录/私有工作区、隐私/安全/审核材料；通过 fnOS 开发者中心审核。

[1.0.20]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.20
[1.0.19]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.19
[1.0.18]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.18
[1.0.17]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.17
[1.0.16]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.16
[1.0.15]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.15
[1.0.14]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.14
[1.0.13]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.13
[1.0.12]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.12
[1.0.11]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.11
[1.0.10]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.10
[1.0.0]: https://github.com/lujih/fnos-opencode/releases/tag/v1.0.0
