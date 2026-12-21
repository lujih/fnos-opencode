# 安全说明与审计（v2.6.5-1 / OpenCode 2.6.5）

## 1. 安全默认

| 控制 | 实现 |
| --- | --- |
| 运行身份 | `run-as: package`（用户 `opencode-fnos`），全程非 root |
| 网络暴露 | opencode 仅监听 `127.0.0.1:PORT`；网关仅监听 Unix Socket（`app.sock` 0700）；无对外端口 |
| 认证 | fnOS 网关校验 NAS 登录态；网关对上游注入 Basic（浏览器不接触密码）；入口 `allUsers=false`；仅管理员可用 |
| 管理员限定 | 网关校验 `X-Trim-Isadmin: true`，否则 403；重复/异常身份头拒绝；`/__gateway/health` 仅返回状态，其余本地路由与管理接口需管理员 |
| CSRF | `POST /__gateway/restart` 与 `PUT /__gateway/ui-settings` 校验：无 Origin（CLI）放行；`Sec-Fetch-Site: same-origin`；或适配器自定义头（`X-Fnos-Adapter`，跨源需 CORS 预检而网关不授权）；或 Origin/Referer 同源且 Referer 位于应用前缀下；跨站/同站异源 403 并记录 WARN 日志（2.0.2；因 fnOS 网关会改写/去掉 Host 端口） |
| 路径安全 | 请求路径解码后 normalize、拒绝 `..`/NUL/反斜杠；转发上游前按段 `encodeURIComponent`；所有 UI/API 路径先经管理员校验，再按前缀反代上游 |
| 权限模型 | 完全使用上游 OpenCode 原生 allow/ask/deny 与交互确认；应用不注入自定义权限规则（仅禁用自更新） |
| 文件边界 | fnOS 授权目录 + 系统 ACL 决定 OS 级可访问范围；应用不声明 data-share、不创建软链 |
| 同源凭据（2.6.3 原生） | 上游 2.6.3 Rune UI 原生以 `credentials: same-origin` 发送 API/SSE/WS/媒体请求（#72149）；fnOS 会话 Cookie 生效、网关注入 `X-Trim-*`。2.1.0 已移除 2.0.1 的 fetch shim（不再包装 `window.fetch`）；跨源请求仍不带凭据（上游行为） |
| 会话资产（2.0.3 起） | 启用上游 `experimental.session_asset`（上游默认关闭）；会话媒体索引/内容经 OpenCode 原生 API 提供，仍经 fnOS 统一网关 + 管理员 + Basic 鉴权；媒体/文档内容来自用户会话，不新增外部出站；会话资产索引保存在 `TRIM_PKGVAR`（随卸载数据策略） |
| 设置同步写入 | 2.0.2 修复：fnOS 网关改写 Host（`$host` 无端口）导致旧 Origin/Host 比较误拒保存；现以浏览器不可伪造的 Sec-Fetch-Site、适配器头（CORS 约束）及 Origin/Referer 校验，正常写入 NAS 快照；跨站请求仍拒绝 |
| 设置同步 | 按 `X-Trim-Userid` 存 `PKGVAR/settings/ui-<uid>.json`（0600，合并写入、1MB 上限）；仅管理员 + 同源可写；仅同步 `opencode.global.dat:*` 等全局 UI 偏好（排除 `server`、`home.servers`、`prompt-history.v1`、`rune.launch.*` 等敏感/历史项及 `opencode.settings:*`、`opencode.window.*`、`opencode.tabs.live.*`）；本地空状态不覆盖 NAS 快照 |
| 上游隔离 | `UPSTREAM`/`wizard_*` 等 fnOS 环境变量从 opencode 子进程剔除；日志不打印密码/Authorization/设置值 |
| 密钥 | 服务密码在 `PKGETC/opencode.password`（0600）；Provider/API Key 由 OpenCode 原生存储（`PKGVAR` 内，0600）；不入日志、不入设置快照 |
| Web 安全 | 上游 Rune UI 的 CSP 原样透传（`script-src 'self' 'wasm-unsafe-eval'`，同源外部脚本允许）；真实上游 `sw.js` 透传（不再 no-op）；MIME nosniff；HTML 响应注入同步脚本后重算长度并移除 ETag；上游子进程仅回环 |
| 日志/生命周期 | `gateway.log` 5MB 轮转；优雅关闭关闭长连接；按 PGID 安全停止；上游子进程与孤儿回收；启动就绪 60s |
| 自更新/远程 | 禁用自更新（`OPENCODE_DISABLE_AUTOUPDATE=1` + `update:"disable"`）；未配置远程隧道/公网端口 |
| 上游一致性 | 分架构（x86/arm）二进制 SHA256/版本/归档校验和；包内无 `server/ui`；`verify-upstream-integrity.sh` / `verify-fpk.sh` 校验；运行时配置仅使用上游支持的 `OPENCODE_CONFIG_CONTENT`（`update:"disable"` + `experimental.session_asset`） |

## 2. 设置同步桥的安全边界

- **不改上游文件**：2.6.1 起 UI（Rune/Wasm）由上游二进制内置提供；网关只在**代理返回的 HTML 响应**中注入同源设置同步脚本（带 `X-Fnos-Adapter` 写请求头；不改磁盘/包内文件；包内不含 `server/ui`，`verify-fpk.sh` 校验）；2.6.3 起同源凭据由上游原生发送，2.1.0 已移除 fetch shim；
- 脚本仅访问同源 `localStorage` 与同源设置接口，不向外部发送数据；不读取/不转发 Cookie 值，不修改 `window.fetch`；
- 快照文件不含 Provider 凭据、会话、服务器连接信息（`server` 键被排除）、提示历史（`prompt-history.v1`）、窗口/标签页状态、草稿/预览（IndexedDB 不同步）；`settings.v3` 中的权限偏好（含自动批准开关）会同步，这是为保持换地址后的行为一致，已由管理员确认；
- 快照读取/写入均要求管理员（`X-Trim-Isadmin`）；写入需通过上述同源/适配器校验（跨站预检不获 CORS 授权）；写入来自我们的注入脚本（带 `X-Fnos-Adapter: ui-sync`）；
- 若旧版本在多个地址留下 `fnos.ui-sync.meta.dirty`，2.0.2 会用较新的 NAS 快照时间戳覆盖更旧的本地 dirty 标记，避免旧设置回写覆盖新快照；
- 手动备份页 `.../__gateway/settings-backup` 仅管理员可访问，导出的 JSON 可能含服务器连接信息，请勿公开。

## 3. 威胁模型与残余风险

| 威胁 | 控制 | 残余风险 |
| --- | --- | --- |
| 提示注入诱导执行命令 | 依赖 OpenCode 原生 ask 确认；fnOS 授权目录 + ACL 限制可访问范围 | 用户确认后仍可能执行危险命令 |
| AI 越权读取用户文件 | fnOS ACL + 网关路径校验 + OpenCode 原生权限确认 | 授权目录内全部内容可见；整目录授权粒度较粗 |
| 密钥泄露 | 0600 文件、日志脱敏；浏览器无密码；设置快照排除 server | 包用户被攻破时可读本地密钥（与所有同用户进程同级） |
| 设置同步注入/伪造 | 管理员 + 同源校验；仅同源脚本；CSP `script-src 'self'`；响应无缓存 | 恶意管理员/同源 XSS 可写设置快照（与直接操作应用同级） |
| 插件/MCP 供应链 | 默认不预装、不登录；用户自行安装自担风险 | 用户安装的插件以包用户权限执行代码 |
| 网关自身漏洞 | 路径规范化、身份头校验、WS upgrade 认证注入、HTML 注入仅管理员可请求的响应、请求体上限、错误隔离 | 需持续安全用例回归 |
| 浏览器兼容性 | 上游 2.6.4+ Rune Web UI 使用标准 async WebAssembly，最低 Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iOS 17.4+）；更旧浏览器显示不支持提示 | 旧浏览器无法使用 UI（可用性风险，非安全漏洞） |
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
