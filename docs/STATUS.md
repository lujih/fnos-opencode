# 项目状态（v2.0.2 / OpenCode 2.6.1，2026-12-18）

## 1. 当前版本与产物

| 项 | 值 |
| --- | --- |
| FPK 版本 | **2.0.2**（修复 fnOS 统一网关下设置跨地址同步；含 2.0.1 同源凭据修复与 2.0.0 的 2.6.1 同步） |
| 上游基线 | OpenCode **2.6.1**；二进制 SHA256 `25c545e46011ddbed9db0bd66c6fd5da406548572e51c74e4b918ed1f02761e6` |
| 官方归档 | `opencode-linux-x64-baseline.tar.gz`（128,270,828 B）；SHA256 `90802c57ae6c1aab322744314812c9ca4c9aee5ea994d3f79d55d48036e5ea02`（与官方 `SHA256SUMS` 一致） |
| 平台 | x86（`os_min_version=1.2.1202`，依赖 `nodejs_v24`） |
| 最新 unsigned | `dist/opencode-fnos-x86-v2.0.2-oc-2.6.1-unsigned.fpk`（**130,538,239 B**，SHA256 `f099f2b36e844ce40cf70293c6df7e0f5cc3dd60abfd521d5e97efc662a70444`） |
| 最新 signed | 待维护者 Root 执行 `sign-build/sign.sh` 生成 `sign-build/opencode-fnos-x86-v2.0.2-oc-2.6.1-signed.fpk` |
| 包结构 | `server/opencode`（2.6.1，内置 Rune UI）+ `server/gateway-proxy.mjs` + `server/UPSTREAM-INFO.json`；**无 `server/ui`** |
| 已安装（本机） | 真机当前为 **2.0.1**（用户 00:37 安装）；打开正常、可改设置，但 2.0.1 设置不会写入 NAS（见 §2）；需升级 **2.0.2** |

## 2. 2.0.1 真机问题：设置跨访问地址不同步（已在 2.0.2 修复）

**现象**：在 IPv6 直连地址（`http://[2409:...]:5666/app/opencode-fnos`）修改偏好设置（自动接受权限、显示智能体等）后，同地址刷新能保留；但打开 HTTPS FN Connect 地址（`https://csxzzorx.fnos.net/...`）时设置是另一套，两边互不同步。

**根因已定位**：
- OpenCode 2.6.1 的偏好设置写入 `localStorage` 的 `opencode.global.dat:settings.v3` 与 `opencode.global.dat:rune.settings`（2.6.1 的二进制 + 测试环境已确认）；
- 2.0.1 的引导脚本本应把变化 `PUT /__gateway/ui-settings` 保存到 NAS 快照，但 fnOS 统一网关的 nginx 对 `/app/` 使用 `Host $host`（**去掉端口**），`trim_http_cgi` 还可能进一步改写 Host；
- 2.0.1 的 CSRF 同源校验比较 `new URL(Origin).host === Host`；IPv6 直连 Origin 含 `:5666`、Host 无端口 → 校验永远失败 → **403**，设置从未写入 NAS（本机无 `settings/` 目录、gateway.log 无 `ui settings saved`、无快照）。每个地址只剩浏览器本地 localStorage，故“各管各的”；
- 2.0.1 把本地改动标为 `dirty`，多个地址互相遗留 dirty 状态，也会导致旧设置回写覆盖。

**2.0.2 修复**：
1. 同源校验改用**浏览器不可伪造**的 `Sec-Fetch-Site: same-origin`、注入脚本附带的 `X-Fnos-Adapter: ui-sync`/`ui-restart` 请求头（跨源需 CORS 预检，网关不授权），或 `Origin` 与 `Referer` 同源且 Referer 位于应用前缀下；跨站/同站异源仍 403 并记录 WARN（origin/host/site/adapter）；
2. 快照 `fnos.ui-sync.meta` 增加 `dirtyAt`：页面加载时若 NAS 快照 `savedAt` 晚于本地 `dirtyAt`，以较新 NAS 快照为准（旧版多地址遗留 dirty 不再互相覆盖）；本地较新修改仍优先上传；
3. `pagehide` 由 sendBeacon 改为带自定义头的 fetch keepalive（sendBeacon 无法携带适配器头）；保存失败时浏览器控制台输出 `[fnos-ui-sync] settings save failed`。

**验证（本地，2.0.2）**：搭建模拟 fnOS 网关（仅 Cookie 有效时注入 `X-Trim-*`；**Host 去掉端口**；两个 origin：`127.0.0.1:8130`、`localhost:8130`）：
- 2.0.1 式请求（无适配器头、Host 去端口）→ 设置保存 403；2.0.2 脚本（带 `X-Fnos-Adapter`）→ 200，`ui settings saved`，快照生成（UID 1000）；
- 在 A 地址切换「自动接受权限」/「显示智能体」→ 等待 → 快照含 `settings.v3`/`rune.settings`；打开 B 地址 → `__FNOS_UI_SYNC__.applied=true`，开关状态与 A 一致（自动接受=开、显示智能体=关）；
- 模拟旧版遗留 `dirty=true, dirtyAt=0` + 旧 `settings.v3` 打开新地址 → 采用较新 NAS 快照（`applied=true`，开关为快照值）；
- 直接伪造 `Origin: http://evil.example` + `Sec-Fetch-Site: cross-site` → 403；同站异源（不同端口）→ 403；无 Origin 的 CLI 管理员 PUT → 200；带 `X-Fnos-Adapter` 且 Host 去端口 → 200；带 Referer（应用前缀）且 Host 去端口 → 200；
- 设置同步旧回归保持：`theme=dark` 跨 origin 恢复、清空 localStorage 恢复、旧 `settings.v3` 迁移回写；
- 包验证：`verify-fpk.sh` 通过（含 `FNOS_UI_CREDENTIAL_SHIM`、`x-fnos-adapter` 特性）。

## 3. 历史修复（保留）

- **2.0.1**：注入适配脚本在页面启动前强制**同源 fetch 凭据**（`credentials: "same-origin"`，跨源不变），修复 2.0.0 在真实 fnOS 下“无法连接到 OpenCode … 没有响应”（Rune UI 同源 API fetch 默认 `credentials: "omit"`，fnOS 网关因无 Cookie 不注入 `X-Trim-*`）；
- **2.0.0**：同步 OpenCode 2.6.1；上游 Rune Web UI 内置于二进制并由 `opencode serve` 提供；网关统一反代 UI/API/WS/SSE；移除静态 UI 构建（无 `server/ui`；FPK 由 ~177 MiB 降至 ~124.5 MiB）；无尾斜杠 308；HTML 注入兼容无 `<head>`；静态资源透传压缩、HTML/API identity；上游 `sw.js` 透传；
- 设置同步范围（2.6.x）：同步 `opencode.global.dat:*` 全局 UI 偏好（`settings.v3`、`rune.settings`、`layout`、`theme` 等）、`opencode-color-scheme`、旧裸 `settings.v3`（迁移）；排除 `server`、`home.servers`、`prompt-history.v1`、`tips.queue`、`plugin.*`、`command.catalog.*`、`rune.launch.*`、`opencode.settings:*`、`opencode.window.*`、`tabs.live`、IndexedDB；
- 构建/校验/签名脚本更新：无 UI 构建；校验二进制 SHA256、归档哈希、无 `server/ui`、`UPSTREAM-INFO.json`、网关特性；`sign.sh` 预检通过（待私钥）。

## 4. 已验证 / 待验证

已验证：
- 官方归档 SHA256 与 `SHA256SUMS` 一致；二进制 SHA256 与 npm 2.6.1 包一致；`verify-upstream-integrity`、`dev-check`、`build-fpk`、`verify-fpk` 全部通过；
- Chromium 160 经网关加载 Rune UI：无 console/CSP/网络错误；`__runeWasm` 启动；
- 设置同步（含 2.0.2 双 origin、Host 去端口、dirtyAt 冲突）、旧设置迁移、同步过滤/安全、API/SSE/PTY WebSocket、中文文件名（2.0.1 阶段直连网关）；
- 2.0.0/2.0.1 真机问题均已复现并定位。

待验证：
- **真机安装 2.0.2** 后，在真实 fnOS 网关（Host 去端口/Cookie 门控）下确认设置 A→B 同步；真实浏览器 JSPI 兼容性；
- 2.0.2 签名与开发者中心上传/审核；
- 终端/模型/AI 对话真机全流程。

## 5. 已知限制 / 风险

- **浏览器要求（P0）**：2.6.1 Rune UI 需要 Wasm JSPI：Chrome/Edge 137+、Firefox 153+、Safari 27+（iPhone/iPad 需 iOS 27+）；旧手机/内置浏览器会显示“Update your browser”页；
- 升级 2.0.2 后，请**先在要保留设置的那个地址打开**（如 IPv6 直连地址）并等待 2–3 秒，再打开另一个地址；因为旧版两个地址都遗留了本地 dirty 状态，首次迁移时“先打开者”的本地设置会写入 NAS 快照；之后以较新快照自动覆盖旧 dirty；
- 窗口/标签页/侧栏/最近路由（`opencode.window.*`、`tabs.live`）不跨 origin 同步（上游按服务器哈希隔离）；全局设置/主题/布局/模型/权限偏好会同步；
- 2.6.1 起 IndexedDB 保存文档/草稿/预览，不在同步桥范围；
- 上游若更改 HTML 注入点/路由约定/localStorage 键名/凭据行为需重新适配；
- 仅 x86；依赖 `nodejs_v24`；fnOS 卸载后可能残留旧目录 ACL（平台行为）。

## 6. 待办（按顺序）

1. Root 运行 `sign-build/sign.sh` 生成 **v2.0.2** 签名包（自动 `verify-fpk.sh`）；
2. 真机应用中心安装/升级 **2.0.2**（保留数据）；按 [NEXT-STEPS.md](NEXT-STEPS.md) 的“先原地址打开 2–3 秒，再换地址”流程验证设置同步；
3. 开发者中心上传 v2.0.2 signed 包 → 解析 → 提交审核（[STORE-SUBMISSION.md](STORE-SUBMISSION.md)，465 字说明）；
4. 推送代码与 `v2.0.2` GitHub Release（需 GitHub 凭据；旧 2.0.0/2.0.1 标注 superseded）；
5. 上线后更新真机验证记录与 Release Notes。

> 历史：v1.0.20 及更早见 git 历史；2.0.0（同源凭据问题）→ 2.0.1（连接修复，但设置保存被误拒）→ 2.0.2（设置同步修复）。
