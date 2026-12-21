# 项目状态（v2.6.5 / OpenCode 2.6.5，2026-12-21 更新）

## 1. 当前版本与产物

| 项 | 值 |
| --- | --- |
| FPK 版本 | **2.6.5**（应用版本号与上游 OpenCode 2.6.5 同步；同步 OpenCode 2.6.5 + 浏览器兼容扩展；保留 2.1.0 的 x86/ARM64、Web UI 崩溃修复与 2.0.x 设置同步/媒体修复） |
| 开发者 / 发布者 | 开发者（上游）`anomalyco/opencode` — https://github.com/anomalyco/opencode；发布者 `lujih/fnos-opencode` — https://github.com/lujih/fnos-opencode |
| 上游基线 | OpenCode **2.6.5**（[v2.6.5](https://github.com/anomalyco/opencode/releases/tag/v2.6.5)，2026-12-19T21:22:27Z） |
| 上游 x86 | `opencode-linux-x64.tar.gz`（129,894,868 B，SHA256 `cf5c9430…`）；二进制 271,182,000 B，SHA256 `e28957f7e74e5e4776cfad70361363d436e0b5bbe744f4dc73d8e046604b6662`，v2.6.5 |
| 上游 arm64 | `opencode-linux-arm64.tar.gz`（127,727,622 B，SHA256 `4e0eff93…`）；二进制 264,686,584 B，SHA256 `c8781f96a411b32462ec1593b0e380d8a163d05fb4a4bb88d35f74a44966fa46`，ELF AArch64 |
| 官方校验 | `.cache/` 两份归档与官方 v2.6.5 `SHA256SUMS` 一致；x86 二进制 `opencode --version` = `opencode v2.6.5`；arm64 在 x86 主机用哈希 + ELF AArch64 校验（未执行） |
| 平台 | **x86** 与 **arm**（`os_min_version=1.2.1202`，依赖 `nodejs_v24`；分架构独立 FPK） |
| 当前 unsigned | `dist/opencode-fnos-x86-v2.6.5-oc-2.6.5-unsigned.fpk`：**132,177,522 B**，SHA256 `6323fe5dc4efdba1344a42e36f30f9894c9b68aae5a7bacdba9eb61d7baec901`<br>`dist/opencode-fnos-arm-v2.6.5-oc-2.6.5-unsigned.fpk`：**131,333,068 B**，SHA256 `7d7ecc4f8b58156481cd064d8e9a9160e8e2b6e294603964e078c793745fd86a` |
| 最新 signed | 维护者已签发（本地 `sign-build/`，不入 git）：`opencode-fnos-x86-v2.6.5-oc-2.6.5-signed.fpk` **132,179,287 B**，SHA256 `695c7421…`；`opencode-fnos-arm-v2.6.5-oc-2.6.5-signed.fpk` **131,334,312 B**，SHA256 `9e3b8fd3…`（含 `META-INF/{signature.json,checksums.json,developer.crt}`） |
| CI 自动打包 | `.github/workflows/ci.yml`：push/PR 自动静态检查 + 构建 x86/arm FPK（有签名 secrets 且为 main push 时签名）并上传 artifact；tag `v2.6.5` 由 `release.yml` 发布 Release（当前 Release 资产为 unsigned，因仓库未配置签名 secrets） |
| 包结构 | `server/opencode`（2.6.5，对应架构）+ `server/gateway-proxy.mjs` + `server/UPSTREAM-INFO.json` + `server/BASELINE`；无 `server/ui`；manifest `platform=x86`/`arm` |
| 已安装（本机） | 真机 x86 当前 **2.6.5 / OpenCode 2.6.5**（`/var/apps/opencode-fnos/manifest` 与 `opencode --version` 于 2026-12-21 核对）；ARM 包仍待 ARM 设备验证 |

## 2. 本轮上游变化（2.6.3 → 2.6.5）

- **浏览器兼容扩展（2.6.4，重点）**：Web UI 改用**标准 async WebAssembly**，不再要求 JSPI；最低 **Chrome/Edge 114+、Firefox 112+、Safari 17.4+、iOS 17.4+**（此前 2.6.1/2.6.3 要求 Chrome/Edge 137+/Firefox 153+/Safari 27+）。旧浏览器可能看到“不支持的浏览器”提示，升级浏览器或使用 2.6.5 后重试。
- **同源反向代理/SSO 会话过期修复（2.6.4）**：Web 顶层页面导航改为 network-first（3s 超时 + 缓存回退，认证重定向/登录页不缓存），修复会话过期后卡在“Connect to a server”的问题；对 fnOS 统一网关会话过期/恢复场景更友好。
- **Web 粘贴与输入**：Rune 运行时更新支持不依赖 `clipboard-read` 的原生 Web 粘贴、更好的 IME 同步与焦点恢复；可缓解此前华为浏览器“Clipboard read denied”警告。
- **2.6.5 亮点**：可配置发送/换行快捷键（Settings › Shortcuts › Prompt）、项目侧栏操作（新建/批量隐藏/关闭标签）、Markdown/HTML 全宽文件预览、Gemini Helium 默认等；以及会话/终端/性能修复。
- **保留**：2.6.3 上游原生同源凭据（#72149）、Rune 运行时越界 panic 修复（#72160/#72165）、旧凭据 shim 移除；`session_asset` 在 2.6.5 仍默认关闭，2.6.5 启动配置继续启用。
- **发布方式决策（2026-12-20）**：评估“启动器 + 运行期更新上游 runtime”方案后，继续采用**一包一版**（每次上游同步发新 FPK）；启动器方案暂不实施。
- **版本号策略（2.6.5）**：应用/FPK 版本号与上游 OpenCode 版本同步（`manifest version = upstream`，由 `dev-check.sh`/`verify-fpk.sh` 强制校验）；开发者链接指向上游仓库、发布者链接指向本仓库。2.2.0 为同上游 2.6.5 的过渡构建，由 2.6.5 替代。

## 3. 本轮验证（2.6.5 / 2.6.5）

- 官方归档/二进制：缓存归档 SHA256 与官方 `SHA256SUMS` 一致；x86 二进制版本 v2.6.5；arm64 ELF AArch64；
- `fetch-upstream.sh 2.6.5 all`、`verify-upstream-integrity.sh`（x86/arm）、`stage-app.sh`、`build-fpk.sh --arch all`、`verify-fpk.sh`（两包）通过；产物见 §1；
- 2.6.5 默认配置下 `GET /api/experimental/session/<id>/asset` 仍为 503（会话资产索引默认关闭）；2.6.5 网关配置启用 `experimental.session_asset` 后，经模拟网关 200；
- 2.6.5 网关 + 2.6.5 x86 经**模拟 fnOS 网关**（Cookie 门控 + Host 去端口）+ Chromium 160：
  - 新 UI（Home）加载，`?settings=` 设置页正常；`window.__FNOS_UI_CREDENTIAL_SHIM__` 为 undefined（旧 shim 已移除）；
  - **237 个请求全部 `cookie=true`、0 失败、0 console 异常**；
  - 设置跨地址同步：A 切换「自动接受权限」「显示智能体」→ `ui settings saved`（3 键/2324 B）、PUT 200；B 打开 `applied=true`，两开关一致，`settings.v3`/`rune.settings` 完全相同（A==B，2164 字符）；
  - 会话资产接口经网关 200；
- 说明：本机没有 Safari/Firefox/旧版 Chrome 可测；2.6.4 浏览器最低版本来自上游 release notes，2.6.5 实测使用 Chromium 160。

## 4. 已知限制 / 风险

- **浏览器最低要求**：Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（上游 2.6.4+）；旧浏览器可能提示不支持；不再要求 JSPI；
- **ARM64 运行未验证**：arm 包在 x86 构建机仅完成归档/二进制 SHA256、ELF AArch64 与 FPK 结构校验，需 ARM 设备安装运行验证；
- 真机 x86 尚未升级 2.6.5；浏览器兼容性（尤其用户的旧手机浏览器）需实测；
- 上游 2.6.4/2.6.5 新增的侧栏/设置项可能带来新的 localStorage 键（`opencode.global.dat:*` 仍在同步白名单范围内）；首次跨地址迁移仍按旧版 dirty 规则，先在原地址打开 2–3 秒再换地址；
- 继续默认启用上游实验性 `session_asset`（会话媒体索引）；
- 2.6.4 的 service worker/导航策略改变由上游原生实现，本项目仅反代+注入设置脚本；若上游未来改变 HTML 注入点或存储键需再适配；
- 旧 2.1.0 依赖 JSPI 的原浏览器要求已过时；升级 2.6.5 可放宽浏览器兼容；
- 一包一版：每次上游更新仍需构建/签名/上架；此前评估的启动器方案暂不实施。

## 5. 待办（按顺序）

1. Root 运行 `sign-build/sign.sh` 生成 **x86 与 arm 的 v2.6.5 signed 包**；
2. x86 真机升级 **2.6.5**（保留数据）：验证新浏览器最低版本兼容性、设置跨地址同步、会话媒体、同源反代会话过期修复、原有崩溃不再出现、快捷键/侧栏等新功能；
3. ARM 真机安装 arm 包并复验；
4. 开发者中心上传 x86/arm v2.6.5 签名包 → 解析 → 提交审核（[STORE-SUBMISSION.md](STORE-SUBMISSION.md)，479 字说明）；
5. 推送代码与 `v2.6.5` GitHub Release（x86+arm 资源；旧版本标注 superseded）；
6. 上线后补充真机（x86 + ARM）验证记录。

> 历史：v1.0.20 及更早见 git 历史；2.0.0 → 2.1.0（OpenCode 2.6.3 + x86/ARM64）→ 2.2.0（OpenCode 2.6.5 过渡构建）→ **2.6.5（应用版本与上游同步 + 浏览器兼容扩展）**。
