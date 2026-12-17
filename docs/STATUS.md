# 项目状态（v2.0.1 / OpenCode 2.6.1，2026-12-18）

## 1. 当前版本与产物

| 项 | 值 |
| --- | --- |
| FPK 版本 | **2.0.1**（2.0.0 的 fnOS 网关同源凭据修复；上游基线重大变化按 major 已升至 2.0.0） |
| 上游基线 | OpenCode **2.6.1**；二进制 SHA256 `25c545e46011ddbed9db0bd66c6fd5da406548572e51c74e4b918ed1f02761e6` |
| 官方归档 | `opencode-linux-x64-baseline.tar.gz`（128,270,828 B）；SHA256 `90802c57ae6c1aab322744314812c9ca4c9aee5ea994d3f79d55d48036e5ea02`（与官方 `SHA256SUMS` 一致） |
| 平台 | x86（`os_min_version=1.2.1202`，依赖 `nodejs_v24`） |
| 最新 unsigned | `dist/opencode-fnos-x86-v2.0.1-oc-2.6.1-unsigned.fpk`（**130,532,941 B**，SHA256 `d84985ae1c874136ccfbc94eece64a9797e0acee34c4143ab7655a96b3ff695a`） |
| 最新 signed | 待维护者 Root 执行 `sign-build/sign.sh` 生成 `sign-build/opencode-fnos-x86-v2.0.1-oc-2.6.1-signed.fpk` |
| 包结构 | `server/opencode`（2.6.1，内置 Rune UI）+ `server/gateway-proxy.mjs` + `server/UPSTREAM-INFO.json`；**无 `server/ui`** |
| 已安装（本机） | 真机已安装 **2.0.0**（00:07）；打开后出现“无法连接到 OpenCode … 没有响应”（见 §2）；需升级 **2.0.1** 复验 |

## 2. 2.0.0 真机问题根因与 2.0.1 修复

**现象（2.0.0 真机）**：从 fnOS 桌面打开应用后，Rune UI 框架已加载，但主区域显示“无法连接到 OpenCode `http://192.168.3.57:5666/app/opencode-fnos` 没有响应。重试”。

**根因**：上游 OpenCode 2.6.1 Rune UI 对同源 API `fetch` 请求设置 `credentials: "omit"`（不发送 Cookie）。fnOS 统一网关以前置 NAS 会话 Cookie 鉴权并向后端注入 `X-Trim-Isadmin/Userid`；API 请求不带 Cookie 时网关不注入身份头，请求无法到达/通过应用网关（401/403）。页面 HTML/脚本导航请求默认带 Cookie，因此 UI 壳能加载，但 API 失败 → 界面报“无法连接”。
- 本地用“仅当 Cookie 存在才注入 `X-Trim-*`”的模拟 fnOS 网关 + Chromium 160 复现：未修复时 49 个 API/资源请求无 Cookie → 401，UI 显示无法连接；修复后 API/WS 请求带 Cookie → 200，UI 完整加载。日志对比见 [VALIDATION.md](VALIDATION.md) §8。

**修复（2.0.1）**：在网关注入的适配脚本最前面加入**同源凭据 shim**：包装 `window.fetch`，仅对**同源**请求强制 `credentials: "same-origin"`（跨源请求保持原样；脚本不读取/不转发 Cookie 值）。上游文件无改动。`window.__FNOS_UI_CREDENTIAL_SHIM__ === true` 可作为回归标记。

**验证**：模拟 fnOS Cookie 门控网关 + Chromium 160 下，2.0.1 页面完整加载（会话/设置/终端 UI 正常）；API/WS 请求均带 Cookie；`fnos_sim` 未再出现 401 API 失败；先前验证（设置同步跨 origin、清缓存恢复、旧 `settings.v3` 迁移、无管理员 403、跨站 403、PTY WS 经网关收发）保持通过。

## 3. 已完成的 2.0.0 变更（保留）

- 同步 OpenCode 2.6.1：官方归档 SHA256 与 `SHA256SUMS` 校验一致；解包二进制与 npm `@opencode/cli-linux-x64(-baseline)@2.6.1` 一致；
- 上游 2.6.1 Web UI 为内置 Rune（Wasm），由 `opencode serve` 提供；网关改为统一反代 UI/API/WS/SSE；移除静态 UI 构建与 `server/ui`；`request` 注入点兼容无 `<head>` HTML；无尾斜杠挂载 308；静态资源透传压缩、HTML/API identity；上游 `sw.js` 透传；
- FPK 由 ~177 MiB 降至 ~124.5 MiB；
- 设置同步扩展支持 2.6.x 键：`opencode.global.dat:*`、`opencode-color-scheme`、旧裸 `settings.v3` 迁移；排除 `server`/`home.servers`/`prompt-history.v1`/`rune.launch.*`/`opencode.settings:*`/`opencode.window.*`/`tabs.live`/IndexedDB；默认合并写入、空状态防误清、离线 dirty 优先；
- 构建/校验/签名脚本更新：删 `build-ui.sh`/`fetch-upstream-source.sh`/`write-build-info.sh`；`verify-upstream-integrity.sh`/`verify-fpk.sh` 校验二进制 SHA256、归档哈希、无 `server/ui`、`FNOS_UI_CREDENTIAL_SHIM` 等。

## 4. 本轮验证摘要

- 官方归档/二进制/版本校验通过；`dev-check.sh`、`verify-upstream-integrity.sh`、`build-fpk.sh`、`verify-fpk.sh` 通过；包 130,532,941 B；
- Chromium 160（JSPI，headless）经网关加载 2.6.1 Rune UI：完整渲染，无 console/CSP/网络错误（仅无 WebGPU 的 CPU 回退 warning）；`__runeWasm` 启动；
- 设置同步：`opencode.global.dat:theme=dark` 在 127.0.0.1 写入 → localhost 自动恢复且 `data-scheme=dark`；清空 localStorage 重载恢复；旧裸 `settings.v3` 快照加载后迁移为 `opencode.global.dat:settings.v3` 并同步回写；
- 同步过滤/安全：排除键不入快照；跨站 PUT 403；无管理员 403；`health` 公开；
- API/WS：`/openapi.json` 175 路径；SSE `/api/event` 收到 `server.connected`；`POST /api/pty` + connect-token + WebSocket 经网关收发 `PTY_OK_261`；中文文件名读取 200；
- 2.0.1 模拟 fnOS Cookie 门控网关：修复前 API 401；修复后 UI 完整加载、API 200、WS Cookie=true；
- **未完成**：真实 fnOS 应用中心安装 2.0.1 后复测；真实浏览器/设备（尤其用户的手机浏览器）是否支持 JSPI；终端/模型/AI 对话真机全流程；签名。

## 5. 已知限制 / 风险

- **浏览器兼容性（P0）**：2.6.1 Rune UI 需要 Wasm JSPI：Chrome/Edge 137+、Firefox 153+、Safari 27+（iPhone/iPad 需 iOS 27+）；旧手机/内置浏览器会显示“Update your browser”页；
- 2.0.1 修复需用 fnOS 统一网关 + **真实浏览器**再验一次（本地模拟已通过）；若仍无法连接需采集网关请求日志（可临时启用 `GATEWAY_LOG_REQUESTS=1`）/浏览器网络记录；
- 窗口/标签页/侧栏/路由状态（`opencode.window.*`、`tabs.live`）不跨 origin 同步（上游按服务器哈希隔离）；全局设置/主题/布局/模型/权限偏好会同步；
- 2.6.1 起 IndexedDB 保存文档/草稿/预览；不在同步桥范围；
- 上游若更改 HTML 注入点/路由约定/localStorage 键名/凭据行为需重新适配；
- 仅 x86；依赖 `nodejs_v24`；fnOS 卸载后可能残留旧目录 ACL（平台行为）。

## 6. 待办（按顺序）

1. Root 运行 `sign-build/sign.sh` 生成 **v2.0.1** 签名包（自动 `verify-fpk.sh`；产物 `sign-build/opencode-fnos-x86-v2.0.1-oc-2.6.1-signed.fpk`）；
2. 真机应用中心安装/升级 **2.0.1**；用支持的浏览器从 fnOS 入口打开，确认 “无法连接” 错误消失、会话/设置/终端/模型可用；
3. 如目标手机浏览器不支持 JSPI，确认替代浏览器/设备方案；
4. 开发者中心上传 v2.0.1 signed 包 → 解析 → 提交审核（[STORE-SUBMISSION.md](STORE-SUBMISSION.md)）；
5. 推送代码与 `v2.0.1` GitHub Release（需 GitHub 凭据；如已配置签名 secrets 自动出 signed 包；旧 2.0.0 Release 标注 superseded）；
6. 上线后更新真机验证记录与 Release Notes。

> 历史：v1.0.20 及更早见 git 历史；2.0.0 为上游 2.6.1 首版（同源凭据问题，被 2.0.1 取代）。
