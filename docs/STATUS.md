# 项目状态（v2.0.0 / OpenCode 2.6.1，2026-12-17）

## 1. 当前版本与产物

| 项 | 值 |
| --- | --- |
| FPK 版本 | **2.0.0**（上游基线重大变化，按 major 处理） |
| 上游基线 | OpenCode **2.6.1**；二进制 SHA256 `25c545e46011ddbed9db0bd66c6fd5da406548572e51c74e4b918ed1f02761e6` |
| 官方归档 | `opencode-linux-x64-baseline.tar.gz`（128,270,828 B）；SHA256 `90802c57ae6c1aab322744314812c9ca4c9aee5ea994d3f79d55d48036e5ea02`（与官方 `SHA256SUMS` 一致） |
| 平台 | x86（`os_min_version=1.2.1202`，依赖 `nodejs_v24`） |
| 最新 unsigned | `dist/opencode-fnos-x86-v2.0.0-oc-2.6.1-unsigned.fpk`（**130,530,480 B**，SHA256 `c8ac4a97364aa9a1f9e9e1ddbfb8e336bc14cc35f2f9063bfc196f94ecef115c`） |
| 最新 signed | 待维护者 Root 终端执行 `sign-build/sign.sh` 生成 `sign-build/opencode-fnos-x86-v2.0.0-oc-2.6.1-signed.fpk` |
| 包结构 | `server/opencode`（2.6.1，内置 Rune UI）+ `server/gateway-proxy.mjs` + `server/UPSTREAM-INFO.json`；**无 `server/ui` 静态 UI**（包体由 ~177 MiB 降至 ~124.5 MiB） |
| 已安装（本机） | 应用中心仍为之前测试版本；本轮需手动安装/升级 v2.0.0 验证 |

## 2. 本轮核心变化（OpenCode 2.5.1 → 2.6.1）

| 项 | 变化 |
| --- | --- |
| 上游 UI 形态 | 2.6.1 的 Web UI 改为 **Rune（Rust/Wasm）**，内置于上游二进制并由 `opencode serve` 直接提供；源码仓 `packages/app` 已不存在 |
| 网关角色 | 从“静态 UI 托管 + API 反代”改为 **统一反代上游 UI 与 API**（`/`、`boot.js`、`app.js`、`app_bg.wasm`、`snippets/*`、`sw.js`、`/api/*`、WS/SSE）；新增无尾斜杠挂载 308 重定向 |
| 设置同步注入 | 由于 UI 由上游提供，网关改为在**代理返回的 HTML 响应**中注入同源引导脚本（上游 HTML 无显式 `<head>` 时注入到 `<html>` 之后）；`sw.js` 透传上游真实 Service Worker，不再返回 no-op |
| 设置同步键策略 | 纳入 `opencode.global.dat:*`（2.6.x 新键：`settings.v3`、`rune.settings`、`layout`、`theme`、`language` 等）与 `opencode-color-scheme`；排除 `server`、`home.servers`、`prompt-history.v1`、`tips.queue`、`plugin.*`、`command.catalog.*`、`rune.launch.*`、`opencode.settings:*`、`opencode.window.*`、`opencode.tabs.live.*`；保留旧裸 `settings.v3` 以兼容 2.5.1 迁移 |
| 构建/发布 | 移除 Bun/UI 构建步骤与 `build-ui.sh`/`fetch-upstream-source.sh`/`write-build-info.sh`；二进制同时以官方归档 SHA256 与官方 `SHA256SUMS` 校验；包内写入 `UPSTREAM-INFO.json`；`verify-fpk.sh` 校验二进制哈希并拒绝包含 `server/ui` 的包 |
| 版本策略 | 2.0.0（FPK 版本独立；上游基线 2.5.x→2.6.x 按 major 处理） |

## 3. 已完成的验证（本轮）

- 官方归档 SHA256 与 `SHA256SUMS` 校验通过；解包二进制 SHA256 与 npm `@opencode/cli-linux-x64-baseline@2.6.1` 完全一致；`opencode --version` = v2.6.1；
- 网关独立测试（Chromium 160 / headless，经 `/app/opencode-fnos/`）：Rune UI 完整加载（session 界面、Wasm 27MB、snippets、sw.js），**无控制台/CSP/网络错误**；
- 设置同步：`127.0.0.1` 写入 `opencode.global.dat:theme=dark` → 换 `localhost` 自动恢复且 `data-scheme=dark`（启动首帧生效）；清空 localStorage 后重载自动恢复；`applied=true`；
- 旧设置迁移：仅含裸 `settings.v3` 的快照在新 origin 加载 → 上游迁移生成 `opencode.global.dat:settings.v3`，同步桥捕获并合并回 NAS；
- 排除键验证：`server`、`prompt-history.v1`、`rune.launch.list`、`home.servers`、`opencode.settings:*`、`opencode.window.*` 未进入快照；
- 网关安全：无管理员头 403；跨站 PUT 403；无尾斜杠 308；健康检查公开；快照按 UID 隔离（0600）；
- API/WS 兼容：`/openapi.json`（175 路径）、SSE `/api/event`、`POST /api/pty` + connect-token + WebSocket PTY（经网关收发 `PTY_OK`）、中文文件名 `/api/fs/read` 200；
- 静态/构建门禁：`dev-check.sh`、`verify-upstream-integrity.sh`、`verify-fpk.sh` 通过；FPK 130,530,480 B（低于 150 MiB 告警阈值）。

详见 [VALIDATION.md](VALIDATION.md)。

## 4. 已知限制 / 风险

- **浏览器兼容性（P0 关注）**：上游 2.6.1 Rune Web UI 依赖 WebAssembly JSPI，要求 Chrome/Edge 137+、Firefox 153+、Safari 27+（iPhone/iPad 需 iOS 27+）。较旧的手机/内置浏览器会显示上游的升级提示页而无法进入 UI。上线前需在目标设备浏览器实测；
- 本次仅完成本机模拟验证，**尚未在真机 fnOS + 用户实际浏览器上完成 2.0.0 验收**（待签名、安装）；
- 窗口/标签页/侧栏/路由状态（`opencode.window.browser.<hash>.dat`、`tabs.live`）不参与跨 origin 同步（哈希基于服务器 origin；保留上游原生行为）；
- 2.6.1 的设置存储含 IndexedDB 文档/草稿；同步桥仅覆盖 localStorage 的全局 UI 偏好；
- 若上游更改 HTML 注入点/路由约定或 localStorage 键名，需要重新适配验证；
- 升级后首次打开会由上游自动迁移 2.5.1 设置；旧版静态 UI 文件不再存在；
- 仅 x86；依赖 `nodejs_v24`；不声明 git/python 强依赖；
- fnOS 卸载后可能残留旧目录 ACL（平台行为，见 [BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）。

## 5. 待办（按顺序）

1. 维护者以 Root 终端运行 `sign-build/sign.sh` 生成签名包并核对 `verify-fpk.sh` 输出；
2. 真机安装/升级 v2.0.0：
   - 用满足 JSPI 要求的浏览器（期望 Chrome/Edge 137+）从 fnOS 桌面入口打开；
   - 验证 UI 加载、会话/项目、设置保存与跨地址自动恢复、旧设置迁移、终端/WS、中文文件名；
   - 若目标手机/平板浏览器不支持 JSPI，确认是否接受该限制或需提供兼容浏览器指引；
3. 更新商店截图（新 Rune 界面）与审核说明（见 [STORE-SUBMISSION.md](STORE-SUBMISSION.md)）；
4. 开发者中心上传 v2.0.0 signed 包 → 解析 → 提交审核（说明：上游 2.6.1 同步 + 新 UI 反代架构 + 设置迁移/同步）；
5. 推送本仓库改动并创建 `v2.0.0` GitHub Release（需维护者 GitHub 凭据；签名 secrets 如已配置则自动出 signed 包）；
6. 发布上线后更新 [STATUS.md](STATUS.md) 与 GitHub Release 资产校验。

## 6. 历史

- v1.0.20 及更早的验证/更新记录见 git 历史与 [CHANGELOG.md](../CHANGELOG.md)；
- 当前上游一致性规则见 [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)。
