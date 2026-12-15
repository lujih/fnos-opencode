# 安全说明与审计（v1.0.20）

## 1. 安全默认

| 控制 | 实现 |
| --- | --- |
| 运行身份 | `run-as: package`（用户 `opencode-fnos`），全程非 root |
| 网络暴露 | opencode 仅监听 `127.0.0.1:PORT`；网关仅监听 Unix Socket（`app.sock` 0700）；无对外端口 |
| 认证 | fnOS 网关校验 NAS 登录态；网关对上游注入 Basic（浏览器不接触密码）；入口 `allUsers=false`；仅管理员可用 |
| 管理员限定 | 网关校验 `X-Trim-Isadmin: true`，否则 403；重复/异常身份头拒绝；`/__gateway/health` 仅返回状态，其余本地路由与管理接口需管理员 |
| CSRF | `POST /__gateway/restart` 与 `PUT /__gateway/ui-settings` 校验 `Origin` 与 `Host` 同源；跨站 403 |
| 路径安全 | 请求路径解码后 normalize、拒绝 `..`/NUL/反斜杠；转发上游前按段 `encodeURIComponent`；静态文件限定在 UI 目录内 |
| 权限模型 | 完全使用上游 OpenCode 原生 allow/ask/deny 与交互确认；应用不注入自定义权限规则（仅禁用自更新） |
| 文件边界 | fnOS 授权目录 + 系统 ACL 决定 OS 级可访问范围；应用不声明 data-share、不创建软链 |
| 设置同步 | 按 `X-Trim-Userid` 存 `PKGVAR/settings/ui-<uid>.json`（0600，合并写入、1MB 上限）；仅管理员 + 同源可写；排除 `server`/`workspace`/`draft` 等敏感/大项；本地空状态不覆盖 NAS 快照 |
| 上游隔离 | `UPSTREAM`/`wizard_*` 等 fnOS 环境变量从 opencode 子进程剔除；日志不打印密码/Authorization/设置值 |
| 密钥 | 服务密码在 `PKGETC/opencode.password`（0600）；Provider/API Key 由 OpenCode 原生存储（`PKGVAR` 内，0600）；不入日志、不入设置快照 |
| Web 安全 | 严格 CSP（含内联脚本 sha256；外部同源脚本允许）；Service Worker 以 no-op 提供；MIME nosniff；上游子进程仅回环 |
| 日志/生命周期 | `gateway.log` 5MB 轮转；优雅关闭关闭长连接；按 PGID 安全停止；上游子进程与孤儿回收；启动就绪 60s |
| 自更新/远程 | 禁用自更新（`OPENCODE_DISABLE_AUTOUPDATE=1` + `update:"disable"`）；未配置远程隧道/公网端口 |

## 2. 设置同步桥的安全边界

- **不改上游文件**：`index.html`/`_assets` 在磁盘与包内保持原样；网关只在 HTTP 响应头部的 `<head>` 注入同源脚本（`verify-upstream-integrity.sh`/`verify-fpk.sh` 校验哈希与无注入标记）；
- 脚本仅访问同源 `localStorage` 与同源接口，不向外部发送数据；
- 快照文件不含 Provider 凭据、会话、服务器连接信息（`server` 键被排除）；`settings.v3` 中权限偏好（含自动批准开关）会同步，这是为保持换地址后的行为一致，已由管理员确认；
- 快照读取/写入均要求管理员（`X-Trim-Isadmin`）；写入需同源；
- 手动备份页 `.../__gateway/settings-backup` 仅管理员可访问，导出的 JSON 可能含服务器连接信息，请勿公开。

## 3. 威胁模型与残余风险

| 威胁 | 控制 | 残余风险 |
| --- | --- | --- |
| 提示注入诱导执行命令 | 依赖 OpenCode 原生 ask 确认；fnOS 授权目录 + ACL 限制可访问范围 | 用户确认后仍可能执行危险命令 |
| AI 越权读取用户文件 | fnOS ACL + 网关路径校验 + OpenCode 原生权限确认 | 授权目录内全部内容可见；整目录授权粒度较粗 |
| 密钥泄露 | 0600 文件、日志脱敏；浏览器无密码；设置快照排除 server | 包用户被攻破时可读本地密钥（与所有同用户进程同级） |
| 设置同步注入/伪造 | 管理员 + 同源校验；仅同源脚本；CSP `script-src 'self'`；响应无缓存 | 恶意管理员/同源 XSS 可写设置快照（与直接操作应用同级） |
| 插件/MCP 供应链 | 默认不预装、不登录；用户自行安装自担风险 | 用户安装的插件以包用户权限执行代码 |
| 网关自身漏洞 | 路径规范化、身份头校验、WS upgrade 认证注入、请求体上限、错误隔离 | 需持续安全用例回归 |
| 公网暴露 | 仅回环 + 网关 | 管理员自行反向代理/端口映射需自担风险 |
| 单用户语义 | 入口仅管理员；单实例 | 多个管理员共享会话/凭据/设置快照按用户 ID 隔离；非多租户 |

## 4. 审计步骤（管理员）

1. `ss -tlnp`：只有 `127.0.0.1:PORT` 与 `app.sock`，无 `0.0.0.0`；
2. `ps -eo user,args | grep opencode-fnos`：进程属主为包用户；opencode 子进程环境无 `TRIM_*`/`wizard_*`；
3. 日志（`/vol1/@appdata/opencode-fnos/logs/gateway.log`）无密码/Authorization/API Key/设置值；
4. `stat -c '%a %U'` 检查 `PKGETC/opencode.password`、`PKGVAR/settings/ui-*.json` 为 `600`；
5. Web UI：未登录访问 `/app/opencode-fnos` 应被 fnOS 拦截；普通用户不可见入口；直达 URL 403；
6. 授权目录外路径读取应失败；撤销授权后重启，旧路径不可访问；
7. `/__gateway/diagnostics` 的 `settingsSync` 仅管理员可见；`/__gateway/health` 无敏感信息。

## 5. 给审核的说明（摘要）

本应用为 AI 编码代理（OpenCode）的社区 fnOS 打包版：非 root、仅回环、统一网关鉴权、仅管理员入口、权限遵循 OpenCode 原生模型、文件访问受 fnOS 授权目录与 ACL 约束、无公网端口、无第一方遥测；用户需自备模型 API Key，模型请求发往用户自选服务商。界面设置自动同步仅存储本机 UI 偏好（不含 Provider 密钥/会话）。详见 [PRIVACY.md](PRIVACY.md)。
