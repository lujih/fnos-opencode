# v2.6.5 全面审查报告

> **历史文档（已过时）**：记录 2.6.5 时期的审查/修复过程，仅供追溯；当前状态见 [STATUS.md](STATUS.md) 与 [VALIDATION.md](VALIDATION.md) §18。

> 审查日期：2026-12-21 · 审查对象：`/vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode`
> 代码版本：`main` = tag `v2.6.5` = `e5164c5`（应用版本 2.6.5，上游 OpenCode 2.6.5）
> 规范基准：飞牛开发者文档全文 `llms-full.txt`（5644 行，附件只读副本）
> 后续修复计划：[REMEDIATION-PLAN-2.6.5.md](REMEDIATION-PLAN-2.6.5.md)。
> **2026-12-21 更新**：已发布修复版 `2.6.5-1`（基于本报告的 M1–M4 代码修复；ARM 真机仍待设备）。本报告保留审查时点结论。
> 结论：**无 P0**；发现 **4 项 P1**、**多项 P2**、若干 P3 加固项。打包骨架、权限模型、统一网关接入和上游一致性总体合规；主要缺口是 ARM 真机验证、许可证文本随包、Release 资产/校验文件与签名门禁。

---

## 1. 基线与事实

| 项 | 实际值 |
| --- | --- |
| 已安装（本机 x86） | **2.6.5 / OpenCode 2.6.5**（`/var/apps/opencode-fnos/manifest`、`opencode --version`，2026-12-21 核对） |
| 本地 unsigned 包 | x86 `dist/opencode-fnos-x86-v2.6.5-oc-2.6.5-unsigned.fpk`，132,177,522 B，`6323fe5d…`<br>arm `dist/opencode-fnos-arm-v2.6.5-oc-2.6.5-unsigned.fpk`，131,333,068 B，`7d7ecc4f…` |
| 本地 signed 包（不入 git） | x86 `sign-build/opencode-fnos-x86-v2.6.5-oc-2.6.5-signed.fpk`，132,179,287 B，`695c7421…`<br>arm `sign-build/opencode-fnos-arm-v2.6.5-oc-2.6.5-signed.fpk`，131,334,312 B，`9e3b8fd3…` |
| GitHub Release `v2.6.5` | 仅 **unsigned** x86/arm 包 + `SHA256SUMS.txt`（仓库未配置签名 secrets） |
| 上游二进制 | x86 归档 `cf5c9430…` / 二进制 `e28957f7…`；arm64 归档 `4e0eff93…` / 二进制 `c8781f96…`，均与官方 2.6.5 `SHA256SUMS` 一致 |

审查方法：逐项对照飞牛文档（常见问题、应用框架、Manifest、环境变量、应用权限、应用资源、应用入口、统一网关、用户向导、应用依赖、运行时、图标、fnpack、Native 案例）；静态审查全部包配置、生命周期脚本、网关代码、构建/签名/发布脚本和文档；在 `/tmp` 用隔离 `GATEWAY_SOCKET`/端口/数据目录做网关实验；对两个架构与 unsigned/signed 包运行 `verify-fpk.sh`、`dev-check.sh`、`verify-upstream-integrity.sh`。未改动任何上游文件。

---

## 2. P1（高优先级）

### R-01 ARM 包未在 ARM 真机验证，却计划与 x86 一起提交
- **位置**：`README.md:237`、`docs/STORE-SUBMISSION.md:25,119`、`docs/VALIDATION.md:214`
- **文档依据**：`llms-full.txt:114`（同架构自行验证可安装可运行）、`llms-full.txt:936`（在计划支持的 fnOS 版本和硬件架构上测试）
- **证据**：arm 包 `platform=arm`、二进制 AArch64 且哈希与基线一致，但从未在 ARM 设备安装/启动；`STORE-SUBMISSION.md:3` 又写“需分别提交 x86 与 arm 两个架构包”。
- **影响**：可能浪费审核资源，或因 ARM 运行问题被拒。
- **建议**：先在 ARM 真机完成安装、启动、UI、会话/终端、媒体、设置同步，再提交 arm；否则本轮只提交 x86，并在商店说明 ARM 待验证。

### R-02 FPK 内缺少 Apache-2.0 许可证全文
- **位置**：`apps/opencode-fnos/app/NOTICE:13-14`；仓库 `THIRD-PARTY-LICENSES/Apache-2.0.txt`
- **证据**：FPK 根只有 MIT `LICENSE`，`app.tgz` 内只有 `NOTICE`；`tar -tzf` 未发现 Apache-2.0 文本。NOTICE 明确说明包含 Apache-2.0 的 `@tnnevol/fnos-gateway` 派生代码。
- **影响**：Apache-2.0 §4(a) 要求再分发时提供许可证副本，属合规风险。
- **建议**：把 `Apache-2.0.txt`（及 `OpenCode-MIT.txt`）放进 `apps/opencode-fnos/app/` 或 FPK 根，并在 NOTICE 引用包内路径；重新构建两个架构。

### R-03 Release 的 `SHA256SUMS.txt` 含 `dist/` 路径，下载后无法校验
- **位置**：`.github/workflows/release.yml` 旧实现（`sha256sum "${FILES[@]}"`）
- **证据**：已发布 Release 的 236 B 文件内容为 `…  dist/opencode-fnos-x86-v2.6.5-oc-2.6.5-unsigned.fpk` 等；用户把两个 FPK 下载到同一目录后 `sha256sum -c` 必然找不到 `dist/`。
- **状态**：**workflow 本轮已修复**（改用 basename 并在发布前 `sha256sum -c` 自检）；**已发布的 `v2.6.5` Release 中旧 `SHA256SUMS.txt` 仍需重新生成/上传**。
- **建议**：用实际资产摘要重新生成裸文件名版本并替换；或重新发布修正后的 Release。

### R-04 “签名包”门禁不强制签名
- **位置**：`scripts/verify-fpk.sh` 旧实现、`sign-build/sign.sh`
- **证据**：unsigned 包仅打印 `unsigned package (local/CI only)` 后仍 `[verify] ok`（退出码 0）；`sign.sh` 对缺少 `META-INF` 也只 WARN。`fnpack build` 无证书时会输出 `Packing failed…` 却可能返回 0。
- **状态**：**本轮已修复**：`verify-fpk.sh` 新增 `--require-signature`（断言 `signature.json`、`checksums.json`、`developer.crt` 同时存在），`sign.sh` 改为 `set -euo pipefail` 并强制使用该模式；unsigned 包在强制模式下实测失败，signed 包通过。
- **建议**：保持该门禁，并在 Release workflow 的签名分支也使用 `--require-signature`（`sign.sh` 已覆盖）。

---

## 3. P2（中优先级）

### R-05 代理 API/WebSocket 缺少同源校验，且 Origin 被改写为回环地址
- **位置**：`gateway-proxy.mjs:212-232`（Origin 重写）、`:345-393`（升级仅校验管理员）、`:1236-1279`（代理请求）
- **证据**：任意 `Origin` 被改成 `http://127.0.0.1:<upstream>`；本地 `/__gateway/restart` 有同源校验，但 `/api/*` 代理和 WS 升级没有。WS 实测带 `Origin: https://evil.example` 仍 101，上游收到回环 Origin。
- **影响**：若 fnOS 会话 Cookie 允许跨站携带（`SameSite=None` 或浏览器行为），存在 CSRF / 跨站 WebSocket 劫持（CSWSH），可触发 PTY、事件流等。实际可利用性取决于 Cookie 策略，未在真实浏览器验证。
- **建议**：对所有非 GET/HEAD 代理请求及 WS 升级执行同源检查（`Sec-Fetch-Site` 必须为 `same-origin`/`none`，或 Origin 与可信 Host 匹配）；校验通过后才改写 Origin；保留原始 Origin 到 `X-Forwarded-Origin` 供审计。

### R-06 并发重启导致 supervisor 状态错乱、进程孤儿/重复
- **位置**：`gateway-proxy.mjs:1106-1131`（exit handler）、`:1180-1226`（stop/restart）
- **证据**：`restart()` 无互斥；两次并发重启时第二个可能看到 `this.child=null` 后立即 `start()`，旧子进程 exit 又把新 child 置空并按崩溃处理；实测日志出现 `upstream ready {"pid":null}`、`upstream exited … SIGKILL`、health `failed`，而实际进程仍存活。
- **建议**：用 in-flight Promise/互斥锁串行化；exit handler 捕获 `child` 并判断 `this.child === child`；stop 在等待退出前不要清空引用；重启前清理 `waitReady` 定时器。

### R-07 `cmd/main` 盲信 `gateway.pid`，status 误报且 stop 可能杀无关进程
- **位置**：`apps/opencode-fnos/cmd/main:39-48`、`:169-201`
- **证据**：`check_process` 只 `kill -0` + 僵尸判断；实测把 `gateway.pid` 指向 `sleep 300` 并放一个假 socket 后，`main status` 返回 0；stop 会对该 PID（若为组长则整组）发 TERM/KILL。上游进程已有 `is_our_upstream` 校验，网关自身没有。
- **建议**：校验 `/proc/<pid>/cmdline` 包含 `gateway-proxy.mjs`（并可记录启动时间/加 flock 锁）；不匹配时只清理陈旧 pid/socket，绝不 kill。

### R-08 启动就绪超时后未清理已启动网关
- **位置**：`cmd/main:144-166`
- **证据**：后台启动网关并写 PID；60 秒未就绪时 `fail` 直接 `exit 1`，网关仍在运行，下一次 `status` 会因 pid+socket 返回 0，与应用中心“启动失败”矛盾。
- **建议**：失败分支先 `stop_app`（或终止网关并等待）再退出；`status` 可增加上游健康检查或明确只表示网关存活。

### R-09 卸载“删除数据”漏删设置快照与 pid 文件
- **位置**：`cmd/uninstall_callback:4-9`；`gateway-proxy.mjs:46,518-519,1085`；`cmd/main:9`
- **证据**：`remove` 分支删除 data/config/state/cache/workspace/backups/logs 与密码文件，但未删 `PKGVAR/settings/ui-<uid>.json`、`gateway.pid`、`upstream.pid`、`settings.env`；`docs/PRIVACY.md` 声称 remove 会删除界面快照。
- **建议**：remove 分支删除 `settings/`、pid 文件、tmp 及剩余 `PKGETC` 配置；keep 分支在文档说明保留内容；同步隐私文档与卸载文案。

### R-10 `cmd/main` 的 stop/status 被启动依赖绑架
- **位置**：`cmd/main:105-126`（curl/Node/密码检查在 case 之前）
- **证据**：`uninstall_init`/`upgrade_init` 调用 `main stop`；若 nodejs_v24 已卸载、curl 缺失或密码文件丢失，stop 返回 1，服务可能继续运行；status 返回 1 而非文档要求的“未运行 = 3”。
- **建议**：curl/Node/密码检查移入 `start_app`；stop 做 best-effort 清理；status 在无进程/socket 时固定 `exit 3`。

### R-11 配置保存依赖未文档化的“系统自动重启”，且文案矛盾
- **位置**：`cmd/config_callback:18-20`；`i18n/zh-CN:15,17`；`i18n/en-US:15,17`
- **证据**：`config.authorizedDirTip` 说“需重启应用才生效”，`config.helpText` 说“保存后 fnOS 会自动重启”；文档只说明 `config_callback` 可用于重启服务，未承诺系统自动重启；`TRIM_DATA_ACCESSIBLE_PATHS` 只在网关启动时读取。
- **建议**：统一文案；无法确认自动重启时由 `config_callback` 做幂等重启（防竞争可用延迟/锁），或明确提示用户手动重启。

### R-12 Release 只有 unsigned，文档却引导用户找 signed
- **位置**：`README.md:109,118,125`；`docs/USER-GUIDE.md:5`；Release `v2.6.5`
- **证据**：Release 资产名均为 `-unsigned.fpk`；文档写“手动安装 Release 中签名 FPK/下载签名包”。
- **状态**：本轮 README/USER-GUIDE 已改为“当前 Release 可能只有 unsigned；signed 由维护者签发或从应用中心获取”；**根本修复是上传 signed 资产或配置签名 secrets**。
- **建议**：把本地两个 signed 包上传到 Release（并更新 SHA256SUMS），或配置 secrets 后重跑 release。

### R-13 文档中的包哈希与已发布 Release 资产不一致
- **位置**：`README.md:108`、`docs/STATUS.md:14`、`docs/VALIDATION.md:30-31`、`docs/STORE-SUBMISSION.md:20`、`dist/README.md:7-8`
- **证据**：Release 资产 x86 132,176,720 B `60cea78b…`、arm 131,329,982 B `aa24376a…`；文档/本地 dist 为 132,177,522 B `6323fe5d…`、131,333,068 B `7d7ecc4f…`。根因是 `UPSTREAM-INFO.json` 的 `builtAt` 时间戳使构建不可复现。
- **建议**：文档只把 Release 的 `SHA256SUMS.txt` 作为权威校验；或固定 `SOURCE_DATE_EPOCH`、去掉 `builtAt`/固定 mtime 使构建可复现后再记录哈希。

### R-14 clean/build/CI 工具链的若干缺陷
- **已修**：
  - `scripts/clean.sh` 在 BASELINE 缺失时回退 `2.6.3`，会误删当前 2.6.5 包 → 改为直接失败；
  - `scripts/build-fpk.sh` 的 `UPSTREAM` 覆盖在校验前改写受跟踪的 `BASELINE` → 改为先校验再写（实测 `UPSTREAM=9.9.9` 不再污染工作树）；
  - `scripts/fetch-upstream.sh` 网络中断留下“有毒缓存” → 改为下载到临时目录、校验后原子 `mv`，缓存哈希不符时自动重下；
  - `ci.yml` 任意分支 push 都会把签名私钥注入仓库脚本 → 改为仅 `main` push 签名，并只在分支 push 触发（避免 tag 重复构建）；
  - `release.yml` 覆盖受跟踪的 `sign-build/developer.crt`、失败时残留临时私钥 → 改为直接传证书路径 + `trap` 清理；
  - `dev-check.sh` 未检查 `sign-build/sign.sh`、未校验网关 `package.json` 版本 → 已纳入；
  - `verify-fpk.sh` 只检查 `server/BASELINE` 存在、不校验内容 → 已增加 `BASELINE == upstream`，并补 `archiveSize`/`binarySize`/`binaryVersion` 与基线对照。
- **仍建议**：
  - `fetch-upstream.sh:54` 在 `pipefail` 下 `find … | head -1` 可能 SIGPIPE；
  - `release.yml` 未运行 `node --check gateway-proxy.mjs`；
  - fnpack 固定 1.3.3，而飞牛文档当前为 1.3.4（升级前需回归）。

### R-15 商店材料曾把“待拍摄截图”写成已完成
- **位置**：`docs/STORE-SUBMISSION.md` 旧版
- **状态**：本轮已改为“待用最终 v2.6.5 签名包在真机拍摄”，避免与真机状态矛盾。

---

## 4. P3（加固/正确性，建议下一版本）

| 类别 | 问题 | 位置 |
| --- | --- | --- |
| 路径 | 前缀不是路径段边界：`/app/opencode-fnosXYZ` 会被反代 | `gateway-proxy.mjs:177` |
| 路径 | `normalize` 后仍用 `includes("..")`，误杀 `my..file.txt` | `gateway-proxy.mjs:179` |
| 头 | Node 会把重复 `X-Trim-*` 合并为逗号字符串，`Array.isArray` 检查无效；实测可写 `ui-ab.json` | `gateway-proxy.mjs:398-402,1256-1258` |
| 头 | 客户端可注入 `X-Forwarded-For/Proto/Real-IP/Forwarded`，WS 与 HTTP 行为不一致 | `gateway-proxy.mjs:225-226,373` |
| 凭据 | 把 fnOS 会话 Cookie 与 `X-Trim-*` 原样转发给上游 | `gateway-proxy.mjs:212-232,362-369` |
| 日志 | 仅启动时轮转 5MB；ERROR 同时写 stderr 和同一日志文件，重复 | `gateway-proxy.mjs:71-90`；`cmd/main:156` |
| WS | `WS_PING_MS` 定义未使用，半开连接永久占用 | `gateway-proxy.mjs:53,389-390` |
| 单实例 | 启动无条件 unlink socket，可抢走运行中实例 | `gateway-proxy.mjs:1303-1315` |
| 退出码 | 监听失败设置 `exitCode=1`，但 `shutdown()` 固定 `process.exit(0)` | `gateway-proxy.mjs:1316-1320,1351` |
| 并发 | 设置快照读-合并-写无锁；同毫秒 tmp 名冲突 | `gateway-proxy.mjs:537-550,843-847` |
| 超时 | HTML 全量缓冲无上限；上游请求无超时；响应开始后错误可能二次写 | `gateway-proxy.mjs:262-330` |
| 密码 | 仅首次生成时 chmod 600；已存在文件不修正 | `cmd/install_callback:19-27` |
| 备份 | `upgrade_init` 备份目录先 755 后 chmod，凭据数据库有短窗口 | `cmd/upgrade_init:9-25` |
| 脚本 | `upgrade_callback` 在 `set -u` 前使用 `TRIM_PKGVAR`；git 初始化早于 PATH 设置 | `cmd/upgrade_callback:2-17` |
| 脚本 | `pick_free_port` 可能返回 >65535；未知命令未写 `TRIM_TEMP_LOGFILE` | `cmd/main:88-97,207` |
| 版本 | 应用版本 = 上游版本后，仅适配层修复无法复用三段式版本；文档允许 `-build` 后缀但门禁只接受 `X.Y.Z` | `scripts/dev-check.sh:25`；`docs/RELEASING.md` |
| 产品 | 多管理员共享同一 OpenCode 实例/工作区，仅 UI 快照按 UID 隔离 | `gateway-proxy.mjs:38-43,512-520,1064` |
| 产品 | 上游子进程环境含 `OPENCODE_PASSWORD`，AI 执行命令可继承 | `gateway-proxy.mjs:1035-1050` |
| 测试 | 仓库无网关单元测试（路径、CSRF、设置合并、并发重启） | `tests/e2e/.gitkeep` |
| 文档 | `manifest` 的 maintainer/distributor 使用仓库 slug 而非团队名；changelog 偏长 | `apps/opencode-fnos/manifest:8-11`；`i18n/*:4` |
| 环境 | `.cache` 出现与基线不符的 `*.tar (1).gz`（可能并发任务产生，非仓库缺陷） | `.cache/` |

---

## 5. 已确认符合的关键项

- **权限**：`run-as=package`、专用用户/组 `opencode-fnos`、无 root、无多余附加组；`config/resource={}`；符合 `llms-full.txt:1444-1540`。
- **统一网关**：`gatewayPrefix=/app/opencode-fnos`、`gatewaySocket=app.sock`、socket 位于 `TRIM_APPDEST` 且实测 `srwx------`（0700）；`allUsers=false + accessPerm=readonly` 正是管理员专用写法；符合 `llms-full.txt:1673-1722,1799-1820,1874-1951`。
- **端口/入口**：`checkport=false` 且自行管理动态端口；`desktop_applaunchname` 与入口 ID 一致；`protocol=""`、`type=iframe`。
- **图标**：`ICON.PNG` 64×64、`ICON_256.PNG` 256×256、入口 `icon_64/256` 齐全，PNG 且 <1024KB。
- **生命周期**：9 个脚本齐全；`main` 支持 start/stop/status 且成功 0、未运行 3、错误 1；启动失败写 `TRIM_TEMP_LOGFILE` 并做就绪检查。
- **向导**：4 个向导为合法 JSON，字段/类型/占位符符合文档，`wizard_keep_data` 被卸载脚本实际读取。
- **上游一致性**：两个架构的归档/二进制与官方 `SHA256SUMS` 一致；仓库无 patch/源码副本/`server/ui`；`UPSTREAM-INFO` 与基线一致。
- **设置同步**：uid 过滤、0700 目录/0600 文件、tmp+rename、1MB 上限、键白名单、注入脚本以外部同源 JS 提供且无 HTML 拼接。
- **部署隔离**：上游只监听 127.0.0.1，网关仅 Unix Socket，Basic 密码只由网关注入，子进程剔除 `TRIM_*`/`wizard_*`，上游 PID 清理前校验 cmdline。

---

## 6. 建议的修复批次

1. **立即（不改变 FPK，本轮已做一部分）**：修正 Release `SHA256SUMS.txt`；把 signed 包上传 Release 或配置签名 secrets；更新过期文档/哈希/截图状态。
2. **下一 FPK 版本（需版本号策略）**：修复 R-05～R-11 及 P3 中路径/头/日志/并发/退出码问题；补 Apache-2.0 许可证文本；重新构建 x86/arm 并真机复验。
3. **流程**：ARM 真机验证后再提交 arm 包；确认适配层单独修复时的版本后缀（如 `2.6.5-1`）策略；为网关补自动化测试。

---

## 7. 验证限制

- ARM 真机运行、旧版 Chrome/Firefox/Safari 兼容、fnOS 保存设置后是否自动重启、CSRF 在真实浏览器中的可利用性（取决于会话 Cookie 的 SameSite）、商店对约 132 MB 包的体积上限：均**未验证**。
- 签名包的密码学有效性未独立验证（fnpack 无 verify 子命令）；已确认包内含 `META-INF/{signature.json,checksums.json,developer.crt}`，嵌入证书与 `sign-build/developer.crt` 一致。
- 本报告基于 `v2.6.5` 时点；后续修复后应重新生成并更新本文档。
