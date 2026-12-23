# v2.6.5 审查问题汇总与后续修复计划

> **历史文档（已过时）**：记录 2.6.5 时期的审查/修复过程，仅供追溯；当前状态见 [STATUS.md](STATUS.md) 与 [VALIDATION.md](VALIDATION.md) §18。

> 状态：**已完成（历史）**（`2.6.5-1` 已构建并通过本地门禁；后续 2.6.6/2.6.7 已继续同步上游） · 基线：应用 `2.6.5` = 上游 OpenCode `2.6.5` · 代码：`main`（审查提交 `77cc0ef`）
> 关联：[REVIEW-2.6.5.md](REVIEW-2.6.5.md)（完整审查报告）、[NEXT-STEPS.md](NEXT-STEPS.md)、[RELEASING.md](RELEASING.md)、[VALIDATION.md](VALIDATION.md)
> 规范基准：飞牛开发者文档全文 `llms-full.txt`（5644 行）


## 0. 执行进度（2026-12-21）

| 批次 | 状态 | 说明 |
| --- | --- | --- |
| M1 版本号与门禁 | ✅ 完成 | `2.6.5-1`；基线段校验；Release tag 允许 `v2.6.5-*` |
| M2 网关安全/进程 | ✅ 代码完成 | 同源/CSRF/WS、Referer、restart 互斥、PID/启动清理、路径/头/日志/并发/超时；13 项集成测试 |
| M3 生命周期/打包 | ✅ 代码完成 | 卸载清理、配置文案、升级备份权限、许可证入包、密码/设置写入检查 |
| M4 测试/CI | ✅ 完成 | `tests/gateway` 13 项；CI/Release 运行；Release 增加 `node --check` |
| M5 真机/ARM | ⏳ 未完成 | 当前真机为 2.6.5，2.6.5-1 未安装；无 ARM 设备，arm 仅交叉校验，不提交商店 |
| M6 签名/Release/上架 | ⏳ 部分 | 2.6.5-1 尚未签名；Release 只发 unsigned 测试包（用户决定）；商店提交 x86 待真机复验 |

- 最终 unsigned 产物：x86 `132,179,100 B` `053c02ca…`；arm `131,337,282 B` `6a4b6397…`。
- 详细验证证据见 [VALIDATION.md](VALIDATION.md) §14；修复清单见 [CHANGELOG.md](../CHANGELOG.md) `[2.6.5-1]`。

---

## 1. 结论摘要

- 审查**无 P0**；**4 项 P1**、多项 P2、若干 P3。
- 打包骨架、manifest、权限模型、统一网关接入、管理员入口、图标、向导和上游一致性总体合规。
- **P1 焦点**：ARM 真机未验证、FPK 缺 Apache-2.0 许可证全文、已发布 Release 的校验文件路径错误、签名门禁曾不强制签名（后者已修）。
- **P2 焦点**：代理 API/WS 的同源校验、并发重启竞态、`cmd/main` 的 PID/失败处理、卸载数据残留、配置重启语义、Release 仅 unsigned、构建不可复现、若干发布工具链问题。
- 本轮已修复**不改变 FPK 内容**的工具链和文档问题（提交 `77cc0ef`）；会改变 FPK 的代码修复留待下一版本，需先确定版本号策略。

---

## 2. 审查时基线事实（2.6.5；修复版进度见 §0）

| 项 | 值 |
| --- | --- |
| 应用版本 / 上游版本 | `2.6.5` / OpenCode `2.6.5`（manifest version = upstream，脚本强制） |
| 开发者 / 发布者 | `anomalyco/opencode` / `lujih/fnos-opencode`（manifest `maintainer*` / `distributor*`） |
| 本机已安装（x86） | `2.6.5` / OpenCode `2.6.5`（2026-12-21 核对） |
| 本地 unsigned | x86 `132,177,522 B` `6323fe5d…`；arm `131,333,068 B` `7d7ecc4f…` |
| 本地 signed（不入 git） | x86 `132,179,287 B` `695c7421…`；arm `131,334,312 B` `9e3b8fd3…` |
| GitHub Release `v2.6.5` | 仅 unsigned x86/arm + `SHA256SUMS.txt`（无签名 secrets） |
| 上游二进制 | x86 `e28957f7…`；arm64 `c8781f96…`，均与官方 2.6.5 归档一致 |
| 平台 / 运行时 | x86 + arm 两个 FPK；`install_dep_apps=nodejs_v24`；`os_min_version=1.2.1202` |

---

## 3. 版本与发布策略（需先决策）

### D1. 一包一版
已于 2026-12-20 决策：继续**一包一版**，不实施启动器 + 运行期更新 runtime 方案。本计划也按该前提展开。

### D2. 适配层单独修复的版本号（建议：`2.6.5-1`）
- 问题：应用版本 = 上游版本后，若只修适配层而上游仍是 2.6.5，三段式版本无法复用；fnOS 不接受重复版本。
- 飞牛文档允许 `X.Y.Z-build`（如 `2.1.3-beta`），因此建议：
  - 首个修复版：`2.6.5-1`，tag `v2.6.5-1`；
  - 门禁比较“基线段”：`version.split('-')[0] == upstream`；
  - 文件名保留完整版本：`opencode-fnos-x86-v2.6.5-1-oc-2.6.5-*.fpk`；
  - Release tag 校验允许 `v<base>` 或 `v<base>-*`。
- 备选：等上游 `2.6.6` 再合入全部修复。**优点是少一个版本；缺点是安全/稳定性修复被推迟。**
- **已决（2026-12-21）**：采用 `2.6.5-1`；`dev-check`/`verify-fpk`/Release tag 校验已支持后缀。

### D3. Release 资产
- 现状：Release 只有 unsigned；本地已有 signed 包。
- 选项 A：配置 `FNPACK_DEVELOPER_KEY` / `FNPACK_DEVELOPER_CERT` secrets，重跑 release；
- 选项 B：把本地 signed 包上传到 `v2.6.5` Release（需更新 `SHA256SUMS.txt`）；
- 选项 C：Release 只放 unsigned 测试包，签名包只在应用中心/维护者处；
- **已决（2026-12-21）**：Release 只保留 **unsigned 测试包**；signed 包留在本地用于商店提交；仍需替换现有带 `dist/` 路径的 `SHA256SUMS.txt`。

### D4. 多管理员工作区
当前所有管理员共享一个 OpenCode 实例和工作区，仅 UI 快照按 UID 隔离。可接受的做法：
- **保持共享**并在用户手册/隐私文档明确说明（成本低）；
- 或按用户隔离实例/工作区（成本高，需改 `cmd/main` 与数据布局）。
- **默认（2026-12-21）**：保持共享并在用户手册/隐私文档明确说明；按用户隔离实例列后续评估。

---

## 4. 问题总清单

> 状态：`已修` = 本轮 `77cc0ef` 已处理；`待修` = 需要改 FPK 或外部 Release；`待决` = 需你决定；`已接受` = 明确不修。
> 证据列的 `file:line` 为审查时点。

### 4.1 P1

| ID | 问题 | 证据 / 位置 | 状态 | 批次 |
| --- | --- | --- | --- | --- |
| R-01 | ARM 包未在 ARM 真机验证，却计划与 x86 一起提交 | `README.md:237`、`docs/STORE-SUBMISSION.md:25,119`、`docs/VALIDATION.md:214`；文档 `llms-full.txt:114,936` | 待修 | M5 |
| R-02 | FPK 缺 Apache-2.0 许可证全文 | `apps/opencode-fnos/app/NOTICE:13-14`；FPK 只有 MIT `LICENSE` | 待修 | M3 |
| R-03 | Release `SHA256SUMS.txt` 含 `dist/` 路径，下载后无法校验 | `release.yml` 旧实现；已发布 Release 附件 | workflow 已修；Release 文件待修 | M0 |
| R-04 | “签名包”门禁不强制签名 | `verify-fpk.sh`、`sign.sh` 旧实现 | 已修 | — |

### 4.2 P2

| ID | 问题 | 证据 / 位置 | 状态 | 批次 |
| --- | --- | --- | --- | --- |
| R-05 | 代理 API/WS 无同源校验，Origin 被改写为回环 | `gateway-proxy.mjs:212-232,345-393,1236-1279`；WS 实测跨站 Origin 仍 101 | 待修 | M2 |
| R-06 | 并发 restart 导致状态错乱、进程孤儿/重复 | `gateway-proxy.mjs:1106-1131,1180-1226` | 待修 | M2 |
| R-07 | `cmd/main` 盲信 `gateway.pid`：status 误报、stop 可能杀无关进程 | `cmd/main:39-48,169-201`；实测假 PID + 假 socket → status 0 | 待修 | M2 |
| R-08 | 启动就绪超时后不清理网关，status 与应用中心矛盾 | `cmd/main:144-166` | 待修 | M2 |
| R-09 | 卸载“删除数据”漏删 `settings/`、pid、`settings.env` | `cmd/uninstall_callback:4-9`；`gateway-proxy.mjs:46,518-519,1085`；`cmd/main:9` | 待修 | M3 |
| R-10 | stop/status 被 curl/Node/密码检查绑架 | `cmd/main:105-126` | 待修 | M2 |
| R-11 | 配置保存依赖未文档化的“系统自动重启”，i18n 文案矛盾 | `cmd/config_callback:18-20`；`i18n/zh-CN:15,17`；`i18n/en-US:15,17` | 待修 | M3 |
| R-12 | Release 仅 unsigned，文档却引导用户找 signed | Release `v2.6.5`；`README.md:109,118,125`；`docs/USER-GUIDE.md:5` | 文档已修；根因待决 | M0 |
| R-13 | 文档包哈希与 Release 资产不一致（构建不可复现） | `UPSTREAM-INFO.json` 的 `builtAt`；文档/本地 vs Release | 待修 | M1/M4 |
| R-14 | 工具链缺陷（部分已修） | 见 §5 的 R-14 子项 | 部分已修 | M1 |
| R-15 | 商店材料把“待拍摄截图”写成已完成 | `docs/STORE-SUBMISSION.md` 旧版 | 已修 | — |

### 4.3 P3 / 加固项

| ID | 类别 | 问题 | 证据 / 位置 | 状态 |
| --- | --- | --- | --- | --- |
| G-01 | 路径 | 前缀不是路径段边界：`/app/opencode-fnosXYZ` 被反代 | `gateway-proxy.mjs:177` | 待修 |
| G-02 | 路径 | `normalize` 后仍用 `includes("..")`，误杀 `my..file.txt` | `gateway-proxy.mjs:179` | 待修 |
| G-03 | 头 | 重复 `X-Trim-*` 被 Node 合并，`Array.isArray` 检查无效 | `gateway-proxy.mjs:398-402,1256-1258` | 待修 |
| G-04 | 头 | 客户端可注入 `X-Forwarded-For/Proto/Real-IP/Forwarded` | `gateway-proxy.mjs:225-226,373` | 待修 |
| G-05 | 凭据 | fnOS 会话 Cookie 与 `X-Trim-*` 被转发给上游 | `gateway-proxy.mjs:212-232,362-369` | 待修 |
| G-06 | 日志 | 仅启动轮转；ERROR 同时写 stderr 和同一文件，重复 | `gateway-proxy.mjs:71-90`；`cmd/main:156` | 待修 |
| G-07 | WS | `WS_PING_MS` 未使用，半开连接永久占用 | `gateway-proxy.mjs:53,389-390` | 待修 |
| G-08 | 单实例 | 启动无条件 unlink socket，可抢走运行中实例 | `gateway-proxy.mjs:1303-1315` | 待修 |
| G-09 | 退出码 | 监听失败被 `process.exit(0)` 掩盖 | `gateway-proxy.mjs:1316-1320,1351` | 待修 |
| G-10 | 并发 | 设置快照读-合并-写无锁；同毫秒 tmp 名冲突 | `gateway-proxy.mjs:537-550,843-847` | 待修 |
| G-11 | 超时/内存 | HTML 全量缓冲无上限；上游请求无超时；响应开始后可能二次写 | `gateway-proxy.mjs:262-330` | 待修 |
| G-12 | 密码 | 仅首次生成时 chmod 600；已存在文件不修正 | `cmd/install_callback:19-27` | 待修 |
| K-01 | 端口 | `pick_free_port` 可能返回 >65535 | `cmd/main:88-97` | 待修 |
| K-02 | 脚本 | `upgrade_callback` 在 `set -u` 前使用变量；git 初始化早于 PATH | `cmd/upgrade_callback:2-17` | 待修 |
| K-03 | 脚本 | 未知命令未写 `TRIM_TEMP_LOGFILE` | `cmd/main:207` | 待修 |
| K-04 | 元数据 | maintainer/distributor 使用仓库 slug 而非团队名 | `manifest:8-11` | 待决 |
| K-05 | 文案 | changelog 过长，偏技术 | `i18n/zh-CN:4`、`en-US:4` | 可选 |
| K-06 | 工具 | fnpack 固定 1.3.3，飞牛文档为 1.3.4 | `README.md:138`；`llms-full.txt:3599-3607` | 待评估 |
| K-07 | 产品 | 多管理员共享一个实例/工作区 | `gateway-proxy.mjs:38-43,1064` | 待决 |
| K-08 | 凭据 | `OPENCODE_PASSWORD` 通过子进程环境传递 | `gateway-proxy.mjs:1035-1050` | 待修/评估 |
| K-09 | 脚本 | 密码生成为空仍继续；`settings.env` 写入失败被忽略 | `cmd/install_callback:19-27`；`cmd/config_callback:16-17` | 待修 |
| K-10 | 进程 | stop 按 PID 杀进程未校验 cmdline（与 R-07 同源） | `cmd/main:171-185` | 待修 |
| K-11 | 备份 | 升级备份目录先 755 后 chmod，凭据 DB 有短窗口 | `cmd/upgrade_init:9-25` | 待修 |
| K-12 | 文档 | `ARCHITECTURE.md` 的 sign-build 缓存/依赖描述过期 | `docs/ARCHITECTURE.md` | 已修 |
| B-01 | CI | Release 未跑 `node --check` | `.github/workflows/release.yml` | 待修 |
| B-02 | 脚本 | `fetch-upstream.sh:54` 在 `pipefail` 下 `find … | head -1` 可能 SIGPIPE | `scripts/fetch-upstream.sh` | 待修 |
| B-03 | 环境 | `.cache` 出现与基线不符的 `*.tar (1).gz` | `.cache/` | 环境问题，不修仓库 |
| B-04 | 商店 | 约 132 MB 包是否有平台上限 | 未验证 | 待验证 |
| B-05 | 签名 | 无法独立验证签名密码学有效性 | fnpack 无 verify 命令 | 限制 |
| DOC-01 | 文档 | 历史章节“（当前）”标记、旧 JSPI 段落 | `docs/ADAPTER-REVIEW.md` 等 | 部分已修 |
| TEST-01 | 测试 | 仓库无网关单元测试（路径/CSRF/设置合并/并发重启） | `tests/e2e/.gitkeep` | 待建 |
| DOC-02 | 文档 | WebGPU 不可用时 Rune 回退 CPU 渲染未说明 | 浏览器 console；`docs/USER-GUIDE.md` | 待补 |
| DOC-03 | 文档 | Release 说明未提示资产为 unsigned | Release `v2.6.5` body | 待补 |

---

## 5. R-14 工具链子项

### 已在 `77cc0ef` 修复
- [x] `clean.sh` 在 BASELINE 缺失时回退 `2.6.3`，会误删当前包 → 现在直接失败；
- [x] `build-fpk.sh` 的 `UPSTREAM` 覆盖在校验前改写受跟踪 `BASELINE` → 先校验再写；
- [x] `fetch-upstream.sh` 下载中断留下“有毒缓存” → 临时目录下载、校验后原子 `mv`，缓存哈希不符自动重下；
- [x] `ci.yml` 任意分支 push 注入签名私钥 → 仅 `main` push 签名，且只在分支 push 触发（避免 tag 重复构建）；
- [x] `release.yml` 覆盖受跟踪证书、失败残留临时私钥 → 传证书路径 + `trap` 清理；
- [x] `release.yml` 的 `SHA256SUMS.txt` 改为裸文件名，并在发布前 `sha256sum -c` 自检；
- [x] `verify-fpk.sh` 增加 `--require-signature`，`sign.sh` 强制使用；
- [x] `verify-fpk.sh` 增加包内 `BASELINE == upstream` 与 `archiveSize`/`binarySize`/`binaryVersion` 断言；
- [x] `dev-check.sh` 纳入 `sign-build/sign.sh` 语法与网关 `package.json` 版本；
- [x] `.gitignore` 增加 `sign-build/SHA256SUMS.txt`、`/SHA256SUMS.txt`、`artifacts/`。

### 仍待处理
- [ ] 已发布 `v2.6.5` Release 的 `SHA256SUMS.txt` 仍是旧格式；
- [ ] `release.yml` 未运行 `node --check`；
- [ ] `fetch-upstream.sh:54` 的 `find | head`；
- [ ] fnpack 1.3.3 → 1.3.4 评估；
- [ ] 构建不可复现（`builtAt`）导致文档哈希漂移；
- [ ] `.cache` 当前文件名/哈希异常（环境问题，需清理）。

---

## 6. 里程碑与批次

### M0 · 立即处理（不改变 FPK，0.5 天）
1. 替换 Release `v2.6.5` 的 `SHA256SUMS.txt` 为裸文件名版本（用实际资产摘要）。
2. 决定 Release 资产策略：配置签名 secrets / 上传本地 signed / 仅 unsigned 测试。
3. 更新 Release 说明：当前资产是否 unsigned、如何安装。
4. 确认文档已如实描述 Release 状态（本轮已部分完成）。

**验收**：下载两个 FPK 到同一目录后 `sha256sum -c SHA256SUMS.txt` 通过；Release 说明与资产一致。

### M1 · 版本号与门禁（0.5 天）
1. 确认 D2（建议 `2.6.5-1`）。
2. 修改 `dev-check.sh`：版本正则允许 `X.Y.Z[-build]`，比较基线段。
3. 修改 `verify-fpk.sh`：`UPSTREAM-INFO.fpkVersion` 与 manifest 一致，基线段匹配上游。
4. 修改 `release.yml`：tag 允许 `v<base>` 或 `v<base>-*`。
5. 修改 `clean.sh`/`sign.sh`/文件名生成，确保完整版本参与匹配。
6. 更新 `docs/RELEASING.md` 的版本历史与规则。

**验收**：`2.6.5-1` 能通过 dev-check/verify-fpk；`2.6.6`（上游未更新）被拒绝；tag `v2.6.5-1` 能通过 release 校验。

### M2 · 网关安全与进程管理（2–3 天）
对应 R-05、R-06、R-07、R-08、R-10、G-01～G-11、K-01、K-03、K-10。

1. **同源/CSRF**（R-05）：
   - 对非 GET/HEAD 代理请求检查 `Sec-Fetch-Site`：存在且非 `same-origin`/`none` 时 403；
   - WebSocket 升级同样检查；无 `Sec-Fetch-Site` 但有 `Origin` 时，与可信 Host 比较（Host 无端口时按 hostname）；
   - 校验通过后再改写 Origin；保留原始 Origin 到 `X-Forwarded-Origin`；
   - 修复 Referer 回退：Referer origin 必须等于应用自身 origin，而不是请求 Origin。
2. **重启互斥**（R-06）：in-flight Promise；exit handler 判断 `this.child === child`；stop 等待退出后才清引用；清理 ready timer。
3. **PID 校验**（R-07/K-10）：`cmd/main` 读取 `/proc/<pid>/cmdline` 必须包含 `gateway-proxy.mjs`；建议加 flock；不匹配只清理 pid/socket。
4. **失败清理**（R-08）：就绪超时先 `stop_app` 再 `exit 1`；status 明确“网关存活”或增加上游健康检查。
5. **stop/status 依赖**（R-10）：curl/Node/密码检查移入 `start_app`；stop best-effort；status 无进程/socket 固定 exit 3。
6. **路径/头/日志**（G-01～G-11）：前缀段边界；按 segment 判断 `..`；重复头检查 `rawHeaders`；剥离 `Forwarded`/`X-Forwarded-*`/`X-Real-IP` 并只写可信值；转发前剥离 NAS Cookie 与 `X-Trim-*`；运行期日志轮转/去重；WS ping 或空闲超时；socket 单实例检查；监听失败正确退出；设置快照按 uid 串行化 + 随机 tmp 名；HTML 缓冲上限与上游超时；响应开始后错误只销毁连接。
7. **端口**（K-01）：`pick_free_port` 上限 65535 并二次校验。

**验收**：
- 新增单元/集成测试覆盖：跨站 POST/WS 被拒、same-origin 通过、无 Sec-Fetch-Site 的旧客户端行为明确；
- 并发两次 restart 后 health 为 running 且只有一个上游；
- 假 PID 不再让 status 返回 0，也不会 kill 无关进程；
- 启动失败后无残留网关；
- 路径穿越/前缀伪装/重复头回归测试全部通过。

### M3 · 生命周期与打包合规（1–2 天）
对应 R-02、R-09、R-11、K-02、K-04、K-05、K-08、K-09、K-11、K-12。

1. `uninstall_callback` remove 分支删除 `settings/`、pid、`settings.env`、tmp；更新隐私文档和卸载文案。
2. `config_callback` 与 i18n 统一“是否自动重启”的语义；不能确认时做幂等重启或明确提示手动重启。
3. `upgrade_init`：`umask 077` 或 `install -d -m 700`；备份前校验路径；`upgrade_callback` 把 `set -u` 与 PATH 放最前。
4. 密码生成后 `[ -s "$PASS_FILE" ] || fail`；`settings.env` 写入失败返回非零；已存在密码文件也 chmod 600。
5. `install_init` 更新磁盘估算注释（当前 FPK 约 132MB，不是 176MB）。
6. `config_callback` 删除未使用的 `APP_MAIN`。
7. Apache-2.0 / OpenCode MIT 许可证文本入包，NOTICE 引用路径。
8. maintainer/distributor 名称是否改为可读团队名（待你确认）。
9. 评估 `OPENCODE_PASSWORD` 是否可以改用 0600 配置文件或最少暴露。
10. changelog 精简（可选）。

**验收**：卸载 remove 后 `PKGVAR`/`PKGETC` 无残留；FPK 内可找到两份第三方许可证；升级失败不改工作树；dev-check/verify-fpk 通过。

### M4 · 可复现构建、CI 与测试（1–2 天）
对应 R-13、R-14 剩余、B-01、B-02、TEST-01、DOC-01。

1. 固定构建时间：`SOURCE_DATE_EPOCH` 或移除 `UPSTREAM-INFO.builtAt`，固定 tar mtime；验证两次构建 SHA256 相同。
2. 文档只引用 Release 的 `SHA256SUMS.txt` 作为权威校验，或记录可复现哈希。
3. `release.yml` 加 `node --check`；修复 `find | head`。
4. 新增 `tests/gateway/`（建议 `node:test`）：
   - 路径：前缀边界、`..`、双重编码、反斜杠、NUL；
   - 头：重复身份头、转发头剥离、Cookie 剥离；
   - 设置：uid 过滤、合并、1MB 上限、并发写；
   - 重启：并发 restart；
   - 同源：跨站/同站/同源/无 Sec-Fetch-Site。
5. 在 CI 中运行测试；ARM 包继续做哈希/ELF/FPK 交叉校验。
6. 文档历史章节清理“当前”标记和旧 JSPI 要求。

**验收**：CI 在 push/PR 上跑测试 + 双架构构建；两次构建哈希一致（如选择可复现）；测试覆盖上述回归。

### M5 · 真机与 ARM 验证（1 天 + ARM 设备）
对应 R-01、D3、D4。

1. x86 真机安装 `2.6.5-1` signed：
   - UI、API/WS、终端、会话媒体、设置跨地址同步、旧设置迁移；
   - 长时间/子代理/媒体面板无 panic；
   - 同源反代会话过期恢复、旧浏览器（华为/Chrome 114+）加载；
   - 授权目录、中文文件名、应用中心状态。
2. ARM 真机安装 arm 包：
   - 安装/启动、UI、API/WS、终端、媒体、设置同步；
   - 记录设备型号与 fnOS 版本到 VALIDATION。
3. 多浏览器矩阵：Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（至少抽测真实设备）。

**验收**：两个架构的验收清单完成；VALIDATION 记录证据；ARM 未完成则商店只提交 x86。

### M6 · 签名、Release 与上架（0.5–1 天）
1. Root `sign-build/sign.sh` 生成两个架构 signed 包；`--require-signature` 通过。
2. Release：上传 signed 或确认 signed secrets；更新 `SHA256SUMS.txt`（裸文件名）；Release Notes 写明架构/浏览器/unsigned 状态。
3. 开发者中心上传 x86（ARM 验证后再传 arm）→ 解析 → 审核说明（更新为最终版本）→ 审核 → 发布上线。
4. 真机升级复验；关闭 Timeline 任务。

**验收**：Release 资产与 SHA 文件可校验；商店包为 signed；上线后 x86（及验证过的 ARM）复验通过。

---

## 7. 测试计划

### 7.1 自动化
- `node --test tests/gateway/*.test.mjs`（新增）；
- `./scripts/dev-check.sh`；
- `./scripts/verify-upstream-integrity.sh "" x86|arm`；
- `./scripts/build-fpk.sh --arch all` + `verify-fpk.sh`（unsigned）；
- `./scripts/verify-fpk.sh <signed> --require-signature`；
- YAML 解析 + `bash -n` all scripts；
- 可复现构建对比（若采用）。

### 7.2 集成（本地）
- 模拟 fnOS 网关：Cookie 门控 + `Host` 去端口 + `X-Trim-*` 注入；
- Chromium 160 访问 UI；
- 双 origin 设置同步；
- 会话资产 API（默认 503 → 启用后 200）；
- 跨站 Origin POST/WS 拒绝；
- 并发 restart。

### 7.3 真机
- x86 与 ARM 各一份验收清单（见 M5）；
- 浏览器矩阵；
- 升级/卸载/重装，数据保留/删除两种选择；
- 端口占用切换；
- fnOS 应用中心 start/stop/status。

### 7.4 不可自动化 / 限制
- 旧版 Chrome/Firefox/Safari 的真实兼容性；
- fnOS 会话 Cookie 的 SameSite 行为；
- 商店 132MB 包上限；
- 签名密码学校验（fnpack 无 verify）；
- ARM 设备可用性。

---

## 8. 发布与回滚

- 每个修复版先 unsigned 构建 + `verify-fpk`，再 signed。
- 版本号 `2.6.5-N` 递增；不要覆盖已发布版本。
- Release 资产保留上一版本 signed 包，便于回滚。
- 数据库回滚：升级前的 `upgrade_init` 备份位于 `PKGVAR/backups/`；回滚旧版可能不兼容新 DB，需在文档明确“回滚会恢复备份，可能丢失升级后数据”。
- 商店版本保留上一个正式版本，审核通过后再发布。

---

## 9. 风险与待决问题

1. **版本后缀是否被商店接受**：飞牛文档允许 `X.Y.Z-build`，但开发者中心/应用中心对 `-1` 的排序与接受度**未验证**；需先上传测试包或咨询平台。
2. **ARM 设备是否可得**：没有 ARM 真机就不能提交 arm 包。
3. **签名 secrets**：未配置时 Release 只能 unsigned；本地 signed 包是否上传需决定。
4. **CSRF 修复回归风险**：加同源限制可能影响旧浏览器/特殊反代；需要真机与浏览器回归。
5. **多管理员共享工作区**：若要求隔离，需较大架构改动。
6. **上游快速迭代**：2.6.6 可能很快发布，需决定是立即 `2.6.5-1` 还是等待。
7. **`.cache` 异常文件**：可能由并发任务产生；清理前确认不属于其他任务。

---

## 10. Definition of Done

- [ ] 所有 P1 关闭（ARM 验证、许可证、Release 校验、签名门禁）。
- [ ] P2 中 R-05～R-13 关闭或有书面接受理由。
- [ ] P3 修复项有测试或明确“已接受”。
- [ ] `dev-check`、`verify-upstream-integrity`（x86/arm）、`build-fpk --arch all`、`verify-fpk`（unsigned+signed）全绿。
- [ ] x86 真机与（如发布）ARM 真机验收完成，VALIDATION 记录证据。
- [ ] Release 资产可校验，signed/unsigned 状态清晰。
- [ ] 商店提交材料与最终包一致（截图、哈希、版本、浏览器要求）。
- [ ] Timeline 任务关闭，文档与 CHANGELOG 更新。

---

## 11. 本轮已完成的修复（`77cc0ef`）

| 文件 | 修复 |
| --- | --- |
| `scripts/fetch-upstream.sh` | 临时目录下载、校验后原子移动；损坏缓存自动重下 |
| `scripts/clean.sh` | BASELINE 缺失时失败，不再回退旧版本 |
| `scripts/build-fpk.sh` | `UPSTREAM` 先校验再写 BASELINE |
| `scripts/verify-fpk.sh` | `--require-signature`；BASELINE/大小/版本断言 |
| `sign-build/sign.sh` | `set -euo pipefail`；强制签名校验 |
| `scripts/dev-check.sh` | 检查 `sign-build/*.sh`、网关 package 版本 |
| `.github/workflows/ci.yml` | 分支触发；仅 main push 签名 |
| `.github/workflows/release.yml` | 裸文件名 SHA 文件 + 自检；证书不覆盖；临时私钥 trap 清理 |
| `.gitignore` | 忽略生成的 SHA 文件/artifact |
| `docs/STATUS.md` 等 | 更新已安装版本、signed 包、截图状态、过期描述 |

---

## 12. 追溯来源

- [REVIEW-2.6.5.md](REVIEW-2.6.5.md)：完整审查报告（P1/P2/P3 与证据）；
- 飞牛开发者文档 `llms-full.txt`（FAQ、应用框架、Manifest、环境变量、权限、资源、入口、统一网关、向导、依赖、运行时、图标、fnpack、Native 案例）；
- 三个并行专项审查：打包规范、网关安全、构建/发布/文档一致性；
- 本地实测：`dev-check`、`verify-upstream-integrity`（x86/arm）、`verify-fpk`（unsigned + signed）、模拟 fnOS 网关 + Chromium 160。
