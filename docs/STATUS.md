# 项目状态（v2.6.6-1 诊断版 / OpenCode 2.6.6，2026-12-22）

## 1. 当前版本与产物

| 项 | 值 |
| --- | --- |
| FPK 版本 | **2.6.6-1**（诊断构建：基于 2.6.6/OpenCode 2.6.6，新增脱敏请求诊断日志；不含 403 根因修复；详见 [CHANGELOG.md](../CHANGELOG.md)） |
| 开发者 / 发布者 | 开发者（上游）`anomalyco/opencode` — https://github.com/anomalyco/opencode；发布者 `lujih/fnos-opencode` — https://github.com/lujih/fnos-opencode |
| 上游基线 | OpenCode **2.6.6**（[v2.6.6](https://github.com/anomalyco/opencode/releases/tag/v2.6.6)，2026-12-20T07:28:46Z） |
| 上游 x86 | `opencode-linux-x64.tar.gz`（130,344,867 B，SHA256 `66c93950…`）；二进制 271,636,656 B，SHA256 `5328c4344c275168580a3c44657079ecfa4edd5d63602cf98acd3aec76463134`，`opencode v2.6.6` |
| 上游 arm64 | `opencode-linux-arm64.tar.gz`（128,178,443 B，SHA256 `503b9673…`）；二进制 265,145,336 B，SHA256 `d5eb9afd279ce040003a899e31dbd872a8cd8c48af4310d259f771623f461712`，ELF AArch64 |
| 官方校验 | `.cache/` 两份归档的大小与 SHA256 与 GitHub Release v2.6.6 资产 digest 一致；x86 二进制 `opencode --version` = `opencode v2.6.6`；arm64 在 x86 主机用哈希 + ELF AArch64 校验（未执行） |
| 平台 | **x86** 与 **arm**（`os_min_version=1.2.1202`，依赖 `nodejs_v24`；分架构独立 FPK） |
| 当前 unsigned | `dist/opencode-fnos-x86-v2.6.6-1-oc-2.6.6-unsigned.fpk`：**132,614,826 B**，SHA256 `a6201a0a5a608ba22559d46ad53c249223cb671dc812127b9f2a5212ef3f994b`<br>`dist/opencode-fnos-arm-v2.6.6-1-oc-2.6.6-unsigned.fpk`：**131,785,366 B**，SHA256 `0f724a2fa26adc1addb0ceb620ad2d4bcf035fd9c101c163d71486e947fa8748` |
| 最新 signed | **2.6.6 与 2.6.6-1 均未签名**；现有本地签名为上一版 2.6.5（不入 git）。商店提交前需用真实私钥重新签发。 |
| CI 自动打包 | `.github/workflows/ci.yml`：push/PR 自动静态检查 + 构建 x86/arm FPK（有签名 secrets 且为 main push 时签名）并上传 artifact；tag `v2.6.6` 由 `release.yml` 发布 Release（按当前决定只保留 unsigned 测试包，不配置签名 secrets）。2.6.6-1 为本地诊断构建，不发布。 |
| 包结构 | `server/opencode`（2.6.6，对应架构）+ `server/gateway-proxy.mjs` + `server/UPSTREAM-INFO.json` + `server/BASELINE`；无 `server/ui`；manifest `platform=x86`/`arm` |
| 已安装（本机） | 真机 x86 当前 **2.6.6 / OpenCode 2.6.6**（2026-12-22 00:12 安装）；**2.6.6-1 诊断包未安装**；ARM 包可构建但仍无 ARM 真机验证 |
| 诊断日志（2.6.6-1） | `/tmp/opencode-fnos-request-diag.log`（0644；仅 method/path/host/origin/sec-fetch-site、Cookie/X-Trim 头是否存在、状态码/拒绝原因/耗时；2 MB 轮转） |

## 2. 本轮上游变化（2.6.5-1 → 2.6.6）

- **GUI 插件（Web / 远程服务器）**：实验性 GUI 插件现在可在 OpenCode Web 与 Desktop 的远程服务器上运行，并按服务器隔离（#73679、#73713）。
- **侧栏与分组**：可折叠 Pinned / Projects 表头、分组行缩进与引导线、表头精简，以及 “Show on row” 改为 “Show”（#73717）。
- **媒体面板**：由 24 项 Newer/Older 分页改为无限滚动，按 48 个文件分批加载并缓存已加载页面（#73639）。
- **性能与渲染**：启动、侧栏切换、时间线滚动、流式 Markdown/工具进度等大量优化；WebGPU 可用时启用双源混合，ARM64 JSON 字符串解码加速；修复紧凑字形崩溃、粗体发虚、选中标题位移等问题。
- **浏览器要求不变**：继续沿用 2.6.4 起的标准 async WebAssembly（Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI）。
- **保留**：2.6.3 上游原生同源凭据（#72149）、Rune 运行时越界 panic 修复（#72160/#72165）、旧凭据 shim 移除；网关继续注入 `experimental.session_asset=true`。
- **版本号策略**：纯上游同步使用 `2.6.6`；仅适配层修复才使用 `2.6.6-N`。开发者链接指向上游仓库、发布者链接指向本仓库。

## 3. 本轮验证（2.6.6 / 2.6.6）

- 官方归档/二进制：缓存归档大小与 SHA256 与官方 v2.6.6 资产 digest 一致；x86 二进制版本 v2.6.6；arm64 ELF AArch64；
- `fetch-upstream.sh 2.6.6 all`、`verify-upstream-integrity.sh`（x86/arm）、`dev-check.sh`、`build-fpk.sh --arch all`、`verify-fpk.sh`（两包）通过；产物见 §1；
- 网关 13 项集成测试全部通过（管理员门槛、HTML 注入、前缀边界、路径穿越、重复头、Cookie/转发头清洗、跨站 POST/WS 拒绝、同源 WS、设置快照权限、并发设置合并、并发重启）；
- 隔离网关 + 2.6.6 x86：`/api/info` 返回 `version=2.6.6`；会话资产接口经网关 **200**；设置 PUT 200 且快照 `0600`；伪造跨站 Origin **403**；`/__gateway/diagnostics` 正常；
- Chromium 1255（Chrome 159）+ CDP 双 origin：
  - A（`127.0.0.1`）79 个请求、B（`localhost`）72 个请求，均无 4xx/5xx、0 console 错误；B 仅 1 个主动中止的 `fetch`（`ERR_ABORTED`）；
  - Service Worker 注册、安装并 `activated`，控制两个客户端；
  - 设置跨地址同步：A 写入自定义键与 `settings.v3` → NAS 快照保存；B 打开后 `applied=true`，两个键均恢复；
  - 本地测试网关使用 `GATEWAY_DEV_BYPASS_ADMIN=1`：CDP 额外请求头不作用于 Service Worker 脚本请求，真实 fnOS 前置网关会为所有请求注入身份头。

## 4. 已知限制 / 风险

- **浏览器最低要求**：Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（上游 2.6.4+）；旧浏览器可能提示不支持；不再要求 JSPI；
- **ARM64 运行未验证**：arm 包在 x86 构建机仅完成归档/二进制 SHA256、ELF AArch64 与 FPK 结构校验，需 ARM 设备安装运行验证；
- **真机 x86 未升级**：当前仍为 2.6.5；2.6.5-1/2.6.6 均未在真机复验；
- **2.6.6 未签名、未发布**：当前只有本地 unsigned 包；GitHub Release 最新为 v2.6.5-1；
- **多浏览器未实测**：仅有 Chromium 1255；Chrome/Edge、Firefox、Safari 的最低版本来自上游说明；
- 上游 2.6.6 新增的侧栏/设置项可能带来新的 localStorage 键（`opencode.global.dat:*` 仍在同步白名单范围内）；首次跨地址迁移仍按旧版 dirty 规则，先在原地址打开 2–3 秒再换地址；
- 继续默认启用上游实验性 `session_asset`（会话媒体索引）；
- Service Worker 由上游原生实现，本项目仅反代+注入设置脚本；若上游未来改变 HTML 注入点或存储键需再适配；
- 一包一版：每次上游更新仍需构建/签名/上架；此前评估的启动器方案暂不实施。

## 5. 待办（按顺序）

1. Root 运行 `sign-build/sign.sh` 生成 **x86 与 arm 的 v2.6.6 signed 包**；
2. x86 真机升级 **2.6.6**（保留数据）：验证 UI、设置跨地址同步、会话媒体、同源反代会话过期修复、Service Worker 与既有崩溃修复；
3. ARM 真机安装 arm 包并复验（无设备前不得提交商店）；
4. 开发者中心上传 x86 的 v2.6.6 签名包 → 解析 → 提交审核（[STORE-SUBMISSION.md](STORE-SUBMISSION.md)）；
5. 推送代码与 `v2.6.6` GitHub Release（x86+arm 资源；旧版本标注 superseded）；
6. 上线后补充真机（x86 + ARM）验证记录。

> 历史：v1.0.20 及更早见 git 历史；2.0.0 → 2.1.0（OpenCode 2.6.3 + x86/ARM64）→ 2.2.0（OpenCode 2.6.5 过渡构建）→ 2.6.5 → 2.6.5-1（适配层安全/生命周期修复）→ **2.6.6（同步 OpenCode 2.6.6）**。
