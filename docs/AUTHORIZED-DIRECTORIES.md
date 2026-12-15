# 私有工作区与授权目录

## 1. 双轨设计

| 类型 | 位置 | 可见性 | 用途 |
| --- | --- | --- | --- |
| 私有工作区（默认） | `$TRIM_PKGVAR/workspace`（`/vol1/@appdata/opencode-fnos/workspace`） | 仅应用包用户 | 默认项目；首次启动 `git init` 以启用快照/undo |
| 授权目录 | 用户选择的 `/vol1/...` 目录 | 按 fnOS 授权模型（ACL 授予包用户） | 让 AI 处理用户指定的 NAS 数据 |

> 本应用**不声明 `data-share`、不创建任何软链**：仅通过 fnOS 的「授权目录」访问用户文件，路径由用户直接输入（或从工作区 `PROJECT-PATHS.md` 复制）。

## 2. 用户流程

1. fnOS → 应用中心 → Fncode for OpenCode → 应用设置 → **可访问文件 / 授权目录** → 添加目录（可多个，选 `/vol1` 下具体子目录，不要选 `/vol1` 根）；
2. 保存后 fnOS 为包用户 `opencode-fnos` 授予对应 ACL，并通过 `TRIM_DATA_ACCESSIBLE_PATHS` 传给生命周期脚本；
3. `cmd/main` 把该变量传给网关；网关用于：
   - 生成工作区 `PROJECT-PATHS.md`（列出完整路径，可直接复制到「打开项目」）；
   - `/__gateway/diagnostics` 中展示 `authorizedDirectories`（`exists/readable/writable`）；
   - **不注入权限规则**：AI 的文件访问与敏感操作完全遵循 OpenCode 原生 allow/ask/deny 与界面确认，操作系统层由 fnOS ACL 兜底；
4. 在 Web UI 中使用授权目录：打开「打开项目」，**直接输入完整路径**（如 `/vol1/1000/docker`）；不能从 `/vol1` 根逐级浏览（根目录权限 000）。

## 3. 路径安全规则（网关侧）

- 只接受 `/vol*` 下路径；`path.normalize` 后拒绝 `..`；
- 尝试 `fs.realpathSync` 解析真实路径（解析失败保留规范化路径，最终以 fnOS ACL 为准）；
- 去重、去尾斜杠；不在日志中打印具体授权路径；
- 撤销授权：重新保存应用设置后重启应用，旧规则/引导重建；进行中的会话可能因权限消失报错；
- 中文/非 ASCII 路径：转发前按段 percent-encode，读取不再 500。

## 4. 已知限制

- 授权目录是整目录授权：目录内所有内容对 AI 可见/可改，请遵循最小授权；
- 只读目录：写入会失败，需保证 ACL 允许写；
- 授权目录**不受**应用卸载影响（应用不会删除用户目录）；但 fnOS 卸载后可能残留旧 ACL（见 [BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）；
- 授权目录内容会被 AI 读取，并可能随对话发送给用户配置的模型服务商（见 [PRIVACY.md](PRIVACY.md)）。

## 5. 故障排查：应用读不到 /vol1 文件

1. **确认已授权**：应用中心 → Fncode for OpenCode → 应用设置 → 授权目录 → 添加 `/vol1/...` 下的**具体子目录**（不要选 `/vol1` 根）；
2. **重启应用**：授权目录通过生命周期环境变量 `TRIM_DATA_ACCESSIBLE_PATHS` 注入，**必须停止并重新启动应用**才生效；
3. **确认注入**：管理员访问 `http(s)://<NAS>:5666/app/opencode-fnos/__gateway/diagnostics`，查看 `authorizedDirectories`：
   - 数组为空 → 授权没配置成功或应用未重启；
   - `readable=false` → fnOS ACL 未授予包用户，检查路径并重新保存设置后重启；
   - `readable=true` 但 UI 仍读不到 → 记录 UI 报错与路径，反馈开发者；
4. 管理员 SSH 验证包用户权限：`sudo -u opencode-fnos ls -la /vol1/<目录>`。
