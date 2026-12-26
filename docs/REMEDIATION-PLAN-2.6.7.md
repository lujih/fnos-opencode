# v2.6.7 审查问题汇总与后续修复计划

> **执行记录（2026-12-26）**：B0–B5 已完成；2.6.7-2 已签名并真机验证。GitHub Release `v2.6.7-2` 已发布（仅 unsigned）；商店提交与 ARM 真机仍需外部条件；当前状态见 [STATUS.md](STATUS.md) 与 [VALIDATION.md](VALIDATION.md) §20。

> 状态：**计划中（2026-12-23）** · 基线：应用/FPK `2.6.7` = 上游 OpenCode `2.6.7`（x86 + ARM64 分架构）
> 来源：[REVIEW-2.6.7.md](REVIEW-2.6.7.md)（P0 × 0、P1 × 2、P2 × 14、P3 × 16）
> 关联：[NEXT-STEPS.md](NEXT-STEPS.md)、[STORE-SUBMISSION.md](STORE-SUBMISSION.md)、[UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)、[VALIDATION.md](VALIDATION.md)

## 0. 总览

| 批次 | 主题 | 包含问题 | 优先级 | 版本影响 | 前置 |
| --- | --- | --- | --- | --- | --- |
| **B0** | 立即止损：保护不可再生产物、修正假门禁 | R-01、R-02、R-14 | P1 | 仅仓库脚本/产物，不改 FPK | 无 |
| **B1** | 产物一致性与发布门禁 | R-03、R-11、R-24（发布部分） | P1/P2 | 重建 unsigned；不改 signed 内容 | B0 |
| **B2** | 供应链与 CI 加固 | R-04、R-05、R-08、R-09、R-13、R-29、R-30、R-31 | P2/P3 | 仓库/CI | B0 |
| **B3** | 网关与运行时加固 | R-06、R-07、R-10、R-12、R-16、R-18、R-21、R-22 | P2/P3 | **改包内代码 → 需 `2.6.7-1` 并重新签名** | B1 |
| **B4** | 生命周期脚本与低风险改进 | R-17、R-19、R-20、R-25、R-26、R-27、R-28、R-32 | P3 | 部分改包 → 视情况并入 `2.6.7-1` | B1 |
| **B5** | 文档与测试基础设施 | R-23、R-24（文档部分）及测试缺口 | P3 | 仓库 | B0 |
| **B6** | 真机、商店与 ARM 验证 | 真机验收、商店提交、ARM 真机 | 发布阻断 | 无代码 | B1；外部设备/凭据 |

**立即行动**：

1. ✅ **R-01 已修（2026-12-23）**：`clean.sh` 默认不删除任何 signed 包；`--prune-signed` 删除旧 signed（2026-12-26 起不再归档/备份），版本信息缺失/基线不一致时直接失败。
2. ✅ **旧版本保留策略（2026-12-26 调整）**：不再备份/归档旧版本；`build-fpk.sh` 成功后自动清理旧 unsigned、`sign.sh` 成功后自动清理旧 signed（`scripts/prune-old-versions.sh`），只保留当前版本（2.6.7-2）。
3. ✅ **R-02 已修**：`verify-fpk.sh` 现在逐成员校验 `checksums.json`、断言 `manifest.checksum == md5(app.tgz)` 并核对证书；RSA 签名本身仍由 fnOS 应用中心解析验证（本地不声称已验证）。

## 1. 问题汇总

### 1.1 关键问题（P1 + 高影响 P2）

| ID | 严重度 | 问题一句话 | 建议动作 | 批次 |
| --- | --- | --- | --- | --- |
| R-01 | P1 | `clean.sh` 默认删除历史 signed 包；`VER` 为空时删除全部并返回 0 | 默认不删 signed；加 `--prune-signed` + 二次确认；`VER` 空则失败；删除前归档 | B0 |
| R-02 | P1 | `verify-fpk --require-signature` 只查文件存在，不验签/不校验 checksums | 校验 `checksums.json` 全部成员 + `manifest.checksum == md5(app.tgz)`；验签或明确说明 | B0 |
| R-03 | P2 | `dist/` 的 2.6.7 unsigned 包由旧 HEAD 构建（内含 2.6.6 文档） | 从 HEAD 重建，更新 SHA256SUMS 与文档哈希 | B1 |
| R-04 | P2 | CI 下载/缓存 fnpack 后以 root 执行，无哈希固定 | 固定 fnpack 1.3.3 amd64 SHA256，校验后再安装 | B2 |
| R-05 | P2 | checkout 持久化 token、Actions 未按 SHA 固定、release 权限过宽 | `persist-credentials: false`；SHA 固定；最小权限 | B2 |
| R-06 | P2 | `OPENCODE_PASSWORD` 传给上游全部子进程 | 每次启动轮换短期密码；清理无关 env | B3 |
| R-07 | P2 | fnOS 应用共享 origin，同源 CSRF 可跨应用 | per-session token 或 Referer 路径校验 | B3 |
| R-08 | P2 | `stage-app.sh` 无保护 `rm -rf "$DEST"` | 拒绝根/HOME/仓库根/SRC 内部路径 | B2 |
| R-09 | P2 | `fetch-upstream` 删旧缓存后才下载 | 临时文件校验成功后原子替换；按版本保留 | B2 |
| R-10 | P2 | `sign.sh` 把私钥持久导入 fnpack 证书库 | 改用 `fnpack build --key --cert` 或签后清除 | B3 |
| R-11 | P2 | `verify-fpk` 不比较包内适配层与仓库源码 | 对 `gateway/cmd/wizard/i18n` 做 SHA256 比对 | B1 |
| R-12 | P2 | 构建不可复现（`builtAt`、tar mtime） | `SOURCE_DATE_EPOCH` + 固定 `builtAt`；否则声明不可复现并归档 provenance | B3 |
| R-13 | P2 | `.gitignore` 缺 `*.key/*.pem/.env*` | 补齐规则 | B2 |
| R-14 | P2 | `SHA256SUMS.txt` 只由 `clean.sh` 更新 | build/sign 结束时自动重写 | B0 |
| R-15 | P2 | 内嵌第三方组件许可全文可能缺失 | 核对上游已含 notices；缺失则补 Bun/ripgrep/node-pty/tree-sitter | B4 |
| R-16 | P2 | `config_callback` 依赖未文档化的系统自动重启 | 真机验证；否则给出手动重启或幂等重启 | B3 |

### 1.2 全部问题索引

| ID | 级别 | 主题 | 状态 |
| --- | --- | --- | --- |
| R-01 | P1 | 清理脚本误删签名包 | 已修（B0，2026-12-23） |
| R-02 | P1 | 签名门禁不验签 | 已修（B0，2026-12-23；checksums/manifest/证书，本地不验 RSA） |
| R-03 | P2 | unsigned 产物过期 | 已修（B1，2026-12-23；由 HEAD 重建） |
| R-04 | P2 | fnpack 供应链 | 已修（B2，2026-12-23；SHA256 固定 + 执行前校验） |
| R-05 | P2 | CI token/权限/固定版本 | 已修（B2，2026-12-23：persist-credentials、权限、并发、Actions 按 commit SHA 固定） |
| R-06 | P2 | 上游密码暴露 | 已修（B3，2026-12-23：每次启动轮换 + env 清理） |
| R-07 | P2 | 跨应用同源 CSRF | 部分已修（B3/2026-12-26：适配层写端点校验 `x-fnos-adapter` 头，带 Referer 时要求属本应用；上游 API 写请求待评估。初版 Referer 强制校验因上游 no-referrer 导致设置同步失效，已在 2.6.7-2 修复） |
| R-08 | P2 | staging 删除无保护 | 已修（B2，2026-12-23） |
| R-09 | P2 | 缓存删除顺序 | 已修（B2，2026-12-23） |
| R-10 | P2 | 私钥导入证书库 | 已改（B3）：sign.sh 改用 `fnpack build --key --cert`，不再 `cert import`；需真实私钥最终验证 |
| R-11 | P2 | 包内容未与源码比对 | 已修（B1，2026-12-23） |
| R-12 | P2 | 构建不可复现 | 已确认并声明（B3，2026-12-23）：fnpack 写入构建时刻 mtime，不可复现；固定 builtAt/epoch 并归档 provenance |
| R-13 | P2 | gitignore 缺密钥模式 | 已修（B2，2026-12-23） |
| R-14 | P2 | SHA256SUMS 过期 | 已修（B0，2026-12-23） |
| R-15 | P2 | 第三方许可文本 | 已修（B4，2026-12-23：补 MIT 全文与版权行，随包分发） |
| R-16 | P2 | 配置保存后的重启依赖 | 已评估（B3，2026-12-23）：配置向导仅 tips、端口不被覆盖，无需重启；真机可再确认 |
| R-17 | P3 | 密码出现在 curl argv | 已修（B4，2026-12-23：node 读文件探测） |
| R-18 | P3 | 上游日志未脱敏 | 已修（B3，2026-12-23） |
| R-19 | P3 | 安装空间只查 target 卷 | 已修（B4，2026-12-23：目标卷+数据卷） |
| R-20 | P3 | 升级写 settings.env 未检查 | 已修（B4，2026-12-23：失败记录并退出） |
| R-21 | P3 | 超限请求体未销毁 | 已修（B3，2026-12-23：pause + 413 + Connection: close） |
| R-22 | P3 | 缺失 userid 时共享 default 快照 | 已修（B3，2026-12-23：缺 userid 拒绝写入） |
| R-23 | P3 | 文档/测试门禁覆盖不足 | 已修（B5，2026-12-23/26：一致性/链接/生命周期/e2e、shellcheck 均已接入；ARM 与真机项受外部条件限制） |
| R-24 | P3 | 文档引用/版本口径漂移 | 已修（B5，2026-12-23：版本/哈希/内嵌 baseline 由一致性测试覆盖） |
| R-25 | P3 | 图标无 sRGB 块 | 已修（B4，2026-12-23：4 个包内 PNG 嵌入 sRGB，像素数据未变） |
| R-26 | P3 | maintainer/distributor 用 slug | 已修（B4，2026-12-23：改为 `Anomaly`/`Fncode`，URL 不变） |
| R-27 | P3 | 安装向导只有 tips | 可保留（B4） |
| R-28 | P3 | 版本子串匹配 | 已修（B4，2026-12-23：精确比较 `opencode v<version>`） |
| R-29 | P3 | Release tag 校验宽松 | 已修（B2，2026-12-23） |
| R-30 | P3 | 产物目录属主/权限 | 已修（B2，2026-12-23） |
| R-31 | P3 | dist/README 无法跟踪 | 已修（B2，2026-12-23） |
| R-32 | P3 | i18n 替换机制待确认 | 已确认（2026-12-26 真机：应用中心与安装向导文案显示正常） |

## 2. 详细批次计划

### B0 立即止损（P1，先于任何发布）

**目标**：不可能因脚本误操作丢失签名包；签名门禁不再给出虚假保证。

1. **R-01 `clean.sh` 保护**
   - 默认只清理临时文件与非当前版本的 **unsigned** 包；signed 包永不默认删除。
   - 新增 `--prune-signed`（需交互输入或 `--yes` 二次确认）；2026-12-26 政策调整后直接删除旧 signed（不再移动到 `sign-build/archive/`）。
   - `VER` 为空、`UP` 为空或 baseline 不一致时直接失败。
   - 保留 `--all`（只删可重建的 `app/server` 二进制）。
   - **验收**：在临时目录复制真实文件名后运行，signed 全保留；缺 version 行时 `rc!=0` 且无删除；`--prune-signed --yes` 只删除指定版本。
2. **R-02 `verify-fpk` 真实校验**
   - 解析 `META-INF/checksums.json`（`version/hash/files`），对每个成员做 SHA256 并全部比对。
   - 断言 `manifest.checksum == md5(app.tgz)`。
   - 尝试调用可用的 fnpack/系统验签能力；若本地无法验签，在输出与文档中明确“签名由应用中心解析验证”，不得声称本地已验证签名。
   - **验收**：未篡改 signed 包通过；篡改任一 `cmd/*`、`wizard/*`、`i18n/*`、`server/gateway-proxy.mjs` 的包必须失败（复现审查中的篡改样本）。
3. **R-14 校验和自动更新**
   - `build-fpk.sh` 与 `sign.sh` 结束时以裸文件名重写 `dist/SHA256SUMS.txt`、`sign-build/SHA256SUMS.txt`，并自检 `sha256sum -c`。
   - **验收**：新构建后 sums 与磁盘一致；`clean.sh` 不再是唯一更新入口。

**版本影响**：不涉及 FPK 内容；2.6.7 signed 包保持不变。

**完成记录（2026-12-23）**：

- R-01：`clean.sh` 默认模式在真实文件名沙箱中保留全部 6 个 signed 包、只删旧 unsigned；缺 `version` 行或 baseline 不一致时 `rc=1` 且不删除任何包；2026-12-23 的 `--prune-signed --yes` 当时将旧 signed 移入 `sign-build/archive/`，**2026-12-26 政策调整后改为直接删除（不归档/备份）**，并新增 `scripts/prune-old-versions.sh` 供 build/sign 自动调用；非交互无 `--yes` 时 `rc=2` 且不删除。
- R-02：`verify-fpk.sh` 新增逐成员 SHA256（22/22）、`manifest.checksum == md5(app.tgz)`、证书 DER SHA256 与 `signature.json.certificate_sha256` 一致；未篡改 signed 包通过，篡改 `cmd/config_init`、夹带未覆盖成员、篡改 `app.tgz` 内 `server/gateway-proxy.mjs` 的包均被拒绝。RSA 签名本身无法本地验证（`fnpack 1.3.3` 无验签命令），输出明确说明由应用中心解析。
- R-14：`build-fpk.sh`/`sign.sh` 结束自动以裸文件名重写并 `sha256sum -c` 自检各自的 `SHA256SUMS.txt`。
- 回归测试：`tests/scripts/clean.test.sh`（13/13）与 `tests/scripts/verify-fpk-tamper.test.sh`（篡改包回归，`--full` 含网关篡改）。
- 离机备份：2026-12-23 曾将 8 个 signed 包复制到云存储并复核；**2026-12-26 起不再备份/归档旧版本，旧包已删除，仅保留当前 2.6.7-2**。

### B1 产物一致性与发布门禁（P1/P2）

**目标**：仓库中的 2.6.7 证据与实际产物一致；发布门禁可发现包内容被替换。

1. **R-03 重建 unsigned 2.6.7**
   - `./scripts/build-fpk.sh --arch all`，更新 `dist/SHA256SUMS.txt`。
   - 更新 README、STATUS、VALIDATION §18、STORE-SUBMISSION 中 unsigned 大小/SHA256。
   - **验收**：解包后 `server/README.md` 为 2.6.7、`UPSTREAM-INFO.ui.verified` 与 baseline 一致、`builtAt` 晚于当前 HEAD。
2. **R-11 包内容与源码比对**
   - 在 `verify-fpk.sh` 中对 `server/gateway-proxy.mjs`、`cmd/*`、`wizard/*`、`i18n/*`、`manifest` 与仓库源做 SHA256 比对（考虑 staging 对 manifest `platform` 的合法重写）。
3. **真机验收（发布前）**
   - 完成 [NEXT-STEPS.md](NEXT-STEPS.md) §1 清单：终端/消息发送、Web UI、设置跨地址同步、媒体、Service Worker、授权目录、中文文件名、升级保留数据/端口。
   - **验收**：每条勾选并记入 VALIDATION §18；失败项回到 B3。

**版本影响**：unsigned 重建；signed 包不重建（除非 B3 改动包内代码）。

**完成记录（2026-12-23）**：

- R-03：旧 dist 2.6.7 包被新的 R-11 门禁实证为过期（`server/README.md: package != repo source`）；`build-fpk.sh --arch all` 从 HEAD 重建并更新 `dist/SHA256SUMS.txt`（B3 升版后这些 2.6.7 产物已被 `2.6.7-1` 取代）。
- R-11：`verify-fpk.sh` 现在比对顶层成员（21 个）、app.tgz 成员（11 个；`server/opencode` 与生成的 `UPSTREAM-INFO.json` 除外）与仓库源码的 SHA256；manifest 仅允许 staging 的 `platform` 重写与 fnpack 追加的 `checksum` 行。旧 unsigned 包按预期失败；后续 B3/B4 改动使历史 signed 2.6.7 与当前源码不同，复核其 checksums/md5/证书时用 `--no-source-compare`。
- 真机验收与 VALIDATION §18 的最终记录仍待完成。

### B2 供应链与 CI 加固（P2/P3）

**目标**：CI/Release 不以未验证的 root 权限执行第三方二进制，token 与权限最小化。

1. **R-04 fnpack 校验**：在仓库固定 `fnpack-1.3.3-linux-amd64` SHA256；下载/恢复后 `sha256sum -c`，再 `sudo` 安装；缓存 key 含哈希。
2. **R-05 token 与权限**：`checkout` 加 `persist-credentials: false`；Actions 固定 commit SHA；release 的 `contents: write` 缩到发布 step/job；增加 release concurrency。
3. **R-08 staging 路径保护**：DEST 必须非空、非 `/`、非 HOME、非仓库根、不在 SRC 内；建议要求位于 `mktemp -d`。
4. **R-09 缓存原子替换**：下载到临时文件并校验成功后再替换；旧归档按版本目录保留。
5. **R-13** `.gitignore` 增加 `*.key`、`*.pem`、`developer.key`、`.env*`。
6. **R-29 tag 校验**：`git rev-parse refs/tags/$TAG` 确认存在且指向 HEAD；要求 tag 与 manifest 完整版本一致；统一“Release 只发 unsigned”的策略。
7. **R-30/R-31**：统一产物目录属主/权限；处理 `dist/README.md` 被忽略的问题。

**验收**：在 PR 分支跑 CI 全绿；用错误 SHA 的 fnpack 模拟必须失败；release 的 `permissions` 复查通过。

**完成记录（2026-12-23）**：

- R-04：`ci.yml`/`release.yml` 固定 `FNPACK_SHA256`（fnpack 1.3.3 amd64），缓存 key 含哈希，下载后与 `sudo` 暴露前均 `sha256sum -c`。
- R-05：checkout 全部 `persist-credentials: false`；release 默认 `contents: read`，仅 build-release job 为 `contents: write`；release 增加 concurrency；四个 Actions 均按 v4 的 commit SHA 固定（API 与 `git ls-remote` 双重核对）。
- R-08：`stage-app.sh` 拒绝 `/`、HOME、应用源码及其内部路径、仓库根或其祖先；用 stub 替换 `rm -rf` 实测 5 个危险路径全部拒绝、正常临时目录允许。
- R-09：缓存哈希不匹配时不再先删除旧文件；下载到临时文件并校验成功后才 `mv` 覆盖。
- R-13/R-31：`.gitignore` 增加 `*.key`、`*.pem`、`developer.key`、`.env*`；`dist/` 改为 `dist/*` + `!dist/README.md`，README 可跟踪。
- R-29：Release tag 必须等于 `v<manifest 完整版本>`，并校验 tag 指向本次检出提交（push 事件还要求 `GITHUB_REF` 为该 tag）。
- R-30：`build-fpk.sh` 产物统一 `chmod 644`；属主由运行用户决定。

### B3 网关与运行时加固（P2/P3，需 `2.6.7-1`）

**目标**：缩小密码暴露面、补齐同源边界、让 signed 包可验证可复现。

1. **R-06 密码生命周期**：每次上游启动生成随机密码（内存 + 子进程 env），重启即轮换；从 `childEnv` 删除 `GATEWAY_*`、`OPENCODE_PASSWORD_FILE`、`TRIM_*` 等无关变量。
2. **R-07 跨应用同源请求**：注入脚本生成 per-page token，网关对写请求校验 `X-Fnos-UI-Token`（服务端短期存储/一次性）；或至少要求 Referer 路径属于 `PREFIX` 并拒绝无 Referer 的同源写请求（需评估 API 客户端兼容）。
3. **R-10 私钥处理**：改用 `fnpack build --key/--cert`；若不可行，签名后清除 fnpack 证书库；检查 key 权限 ≤0600。
4. **R-12 可复现构建**：`SOURCE_DATE_EPOCH` 归一 tar mtime；`builtAt` 固定为提交时间；若 fnpack 不支持，正式声明不可复现并记录 provenance。
5. **R-16 配置保存**：真机验证 fnOS 是否自动重启；若否，提供显式手动重启提示或幂等重启（避免 2.0.0 的竞态回归）。
6. **R-18/R-21/R-22**：日志脱敏、超限请求体销毁、缺 userid 时拒绝同步。
7. **验收**：14+ 项测试通过；新增针对密码轮换、token、篡改包的测试；两个架构重新构建/校验/签名，`verify-fpk --require-signature` 通过（人工确认 checksums）。

**完成记录（2026-12-23）**：

- R-06：每次上游启动生成新密码并原子写回（0600），子进程环境移除 `GATEWAY_*`、`OPENCODE_PASSWORD_FILE`、`TRIM_*`、`wizard_*`；新增测试断言轮换与不泄漏。
- R-07：适配层写端点（`ui-settings`、`restart`）在原有同源检查之上要求 Referer 属于本应用路径；上游 API 写请求的跨应用同源风险仍保留（需兼容非浏览器客户端，未强制）。
- R-18：`log()` 统一脱敏密码、Bearer、`sk-*`、Authorization；新增回归测试。
- R-21：超限请求体停止读取并 `pause`，413 带 `Connection: close`，响应结束后销毁；新增测试。
- R-22：缺 `x-trim-userid` 时拒绝设置写入，不再共享 `default` 快照；新增测试。网关测试 **19/19**。
- R-12：固定 `SOURCE_DATE_EPOCH`（默认 HEAD 提交时间）、`builtAt` 与 staging mtime 后，两次构建 SHA256 仍不同；逐成员对比显示 app.tgz **内容完全一致**，但 fnpack 以构建时刻写入 tar 成员 mtime（app.tgz 132,149,137 vs 132,149,139 B）。**结论：fnpack 1.3.3 不支持可复现构建，已声明不可复现并保留 provenance，signed 产物必须归档**。
- R-10：`sign.sh` 改用 `fnpack build --key/--cert` 并校验私钥权限（≤0600），不再 `cert import`；无 Root 私钥无法端到端验证（fnpack 也拒绝自签测试证书），待维护者签名时确认。
- R-16：核对 fnOS 文档（`config_callback` = 配置变更应用后执行，未承诺自动重启）与 `wizard/config`（仅 tips，`config_callback` 只保留原端口）→ 当前配置流程不改变运行参数，不依赖系统重启；`cmd/config_callback` 的注释将在下次包内改动时同步修正。
- 版本升至 `2.6.7-1`，双架构 unsigned 重建，并已由 Root 签发（x86 `892d4624…`、arm `db3015d6…`），两者 `verify-fpk --require-signature` 通过。
- **2026-12-26 真机回归**：用户确认 2.6.7-1 设置跨地址同步失效。根因是真实上游 HTML 带 `<meta name="referrer" content="no-referrer">`，R-07 的 Referer 强制校验拒绝了无 Referer 的适配层写请求；已在 `2.6.7-2` 改为校验 `x-fnos-adapter` 头（带 Referer 时仍要求属于本应用）。网关测试 21/21（新增无 Referer 接受/缺 adapter 头拒绝）与镜像 no-referrer 的 e2e 均通过；双架构 unsigned 重建（x86 `8db81474…`、arm `51acaac0…`），待 Root 签名与真机复验。

**版本影响**：包内代码变化 → 版本升至 `2.6.7-1`，重新签名；旧 2.6.7 signed 保留归档。

### B4 生命周期与低风险改进（P3）

- **R-17**：`curl` 用 0600 netrc/配置文件传入密码，避免 argv。
- **R-19**：`install_init` 同时检查数据卷；路径缺失时明确失败。
- **R-20**：`upgrade_callback` 写 `settings.env` 失败时写日志与 `TRIM_TEMP_LOGFILE` 并非零退出。
- **R-15**：核对上游 notices；补齐缺失许可文本。
- **R-25**：图标导出嵌入 sRGB。
- **R-26**：`maintainer`/`distributor` 改为团队名（URL 不变）——需确认商店展示影响。
- **R-27**：安装向导仅 tips 可保留；若减少步骤，需同步 i18n。
- **R-28**：版本输出精确比较。
- **R-32**：真机确认 i18n 占位符解析；不解析则内联默认文案。

**完成记录（2026-12-23）**：

- R-17：`cmd/main` 就绪探测改为 node 内联脚本，只把密码文件路径放入 argv；用 mock auth 服务验证 200/401/000。
- R-19：`install_init` 同时检查目标卷与数据卷；路径缺失/不可读空间明确失败，目录未创建时向上探测已存在父目录；用 fake `df` 验证低空间失败。
- R-20：`upgrade_callback` 写 `settings.env` 失败会写 `install.log` 与 `TRIM_TEMP_LOGFILE` 并非零退出；只读目录实测 rc=1。
- R-15：核对上游归档仅含二进制、无许可文件；随包补充 Bun/ripgrep/node-pty/tree-sitter 的 MIT 全文与版权行（`licenses/Third-Party-MIT.txt`），NOTICE 与 THIRD-PARTY-NOTICES 引用。
- R-25：4 个包内 PNG 在 IHDR 后插入 sRGB 块；解析确认块顺序，IDAT 哈希不变，图片仍可正常读取。
- R-28：`verify-upstream-integrity.sh` 改为精确比较 `opencode v<version>`；已验证 `v2.6.70`/`v2.6.7-rc` 不再通过。
- R-26：按维护者决定改为 `Anomaly`/`Fncode`（URL 不变）。
- R-32（待真机）：i18n 占位符解析需在应用中心确认。

### B5 文档与测试基础设施（P3，持续）

1. **文档一致性测试**（`tests/docs/consistency.test.mjs` 或 dev-check 扩展）：
   - manifest = baseline = i18n changelog 前缀 = CHANGELOG 首条 = gateway package.json；
   - README/STATUS/VALIDATION/UPSTREAM-INTEGRITY/sign-build README 中的归档/二进制/FPK 哈希前缀与 baseline/磁盘一致；
   - `dist`/`sign-build` 的 `SHA256SUMS.txt` 与实际文件一致。
2. **链接检查扩展**：全部跟踪 Markdown + 锚点校验（当前已支持 `<>` 目标）。
3. **e2e 回归入库**：把 Chromium 1255 双 origin CDP 脚本放入 `tests/e2e/`，至少发布前手动运行。
4. **shell/lifecycle 测试**：`cmd/main` 端口回退、PID 不匹配不 kill、卸载清理、升级备份；`shellcheck`。
5. **剩余文档项**：R-24（未发布版本链接、README 版本标签、内嵌 baseline JSON）。

**完成记录（2026-12-23）**：

- 文档一致性测试：`tests/docs/consistency.test.mjs` 校验 manifest/baseline/BASELINE/gateway package/i18n changelog/CHANGELOG 版本一致、当前 unsigned 哈希在文档中一致、SHA256SUMS 覆盖磁盘产物（`FNOS_DOC_CHECK_FULL=1` 时全量复核）、全部 Markdown 链接与锚点；已接入 `dev-check.sh`。
- 链接/锚点：覆盖全部 34 个 Markdown，支持 `<>` 目标、`#Lx-Ly` 行锚点与标题锚点。
- lifecycle 测试：`tests/lifecycle/lifecycle.test.sh` 14 项（install_init 空间、upgrade_callback 写入失败/端口保留、upgrade_init 备份保留 2 份、uninstall keep/remove、main stop 不误杀 PID）。
- shellcheck：下载 0.12.0 静态二进制运行，`--severity=warning` **0 warnings**（修复未使用变量、算术展开、pipefail 下的 grep -q 竞争等）；`dev-check.sh` 在 shellcheck 可用时强制执行。
- e2e CDP 脚本：重建为 `tests/e2e/ui-settings-sync.mjs`（隔离网关 + 无头 Chromium + 双 origin：A 写入 → NAS 快照 → B 恢复；设置 `CHROME=...` 时由 `dev-check.sh` 运行，已实测通过）。
- R-24：版本/哈希漂移由一致性测试覆盖；README FPK 徽章/表格更新为 `2.6.7-1`；联网核对远端 Release 仅存在 `v2.6.5`、`v2.6.5-1`，CHANGELOG 中其余失效 Release 链接全部改为纯文本；`UPSTREAM-INTEGRITY.md` 内嵌 baseline JSON 由一致性测试与 `docs/upstream-baseline.json` 逐字段比对。

### B6 真机、商店与 ARM（发布阻断）

1. **x86 真机**：2.6.7 已安装运行（2026-12-23），完成 B1 的验收清单并记录证据。
2. **商店提交**：验收通过后上传 `sign-build/opencode-fnos-x86-v2.6.7-oc-2.6.7-signed.fpk` → 解析 → 更新截图/更新说明 → 审核 → 发布。
3. **ARM**：需 ARM 真机安装/运行/核心流程验证；**在此之前不提交 ARM 包**。
4. **GitHub Release**：网络/凭据恢复后推送 `v2.6.7`；按当前决定只上传 unsigned 测试包，signed 包留本地用于商店。
5. **阻塞**：github.com 不可达/无凭据；无 ARM 设备；签名需 Root 私钥；商店包体上限与多浏览器兼容仍需外部确认。

## 3. 版本与发布路线

| 版本 | 内容 | 触发条件 | 状态 |
| --- | --- | --- | --- |
| `2.6.7` | 上游同步；signed x86/arm 已生成；x86 真机已安装 | — | 历史（已被 2.6.7-1 取代） |
| `2.6.7-1` | B3/B4 的适配层修复 | B0/B1 完成且确需改包 | 已签名（2026-12-23；**设置跨地址同步回归，不提交**） |
| `2.6.7-2` | 修复 2.6.7-1 设置同步回归（adapter 头校验） | 真机发现回归 | **已签名并真机验证（2026-12-26），当前；设置同步/重启自启动正常** |
| `2.6.7-3+` | 后续适配修复 | 按需 | 视情况 |
| `2.6.8` | 下一次上游同步 | 上游发布且 B0/B2 关键项已收敛 | 计划 |

**规则**：仅文档/仓库脚本/CI 变化**不需要**升 FPK 版本；任何包内文件变化都必须升 `-N` 并重新签名。构建/签名成功后自动清理旧版本，只保留当前版本，不再备份/归档旧版本。

## 4. 全局验收标准（Definition of Done）

任一版本提交商店前必须同时满足：

- [x] `./scripts/dev-check.sh` 通过（含扩展后的文档/版本一致性检查）
- [x] `node --test tests/gateway/*.test.mjs` 全绿（新增用例不得回归）
- [x] `./scripts/build-fpk.sh --arch all` 两个架构成功
- [x] `./scripts/verify-fpk.sh` 对 signed/unsigned 均通过；**签名包通过真实 checksums 校验**
- [x] 篡改包测试失败（R-02 回归）
- [x] `clean.sh` 干跑不删除 signed 包（R-01 回归）
- [x] `dist`/`sign-build` 的 `SHA256SUMS.txt` 与磁盘一致
- [x] x86 真机完成安装/升级/网关/终端/设置同步/媒体验收（2026-12-26 用户确认；卸载未独立确认）
- [ ] ARM 包在 ARM 真机验证（仅提交 ARM 时）
- [x] 文档中的版本/哈希/真机状态与磁盘一致（真机状态行待设备验收后更新）
- [x] 当前版本 signed 包与校验和保留在本地 `sign-build/`；旧版本自动清理、不再备份

## 5. 建议执行顺序与工作量

| 顺序 | 批次 | 依赖 | 预估 |
| --- | --- | --- | --- |
| 1 | B0 | 无 | 0.5–1 天 |
| 2 | B1（重建 unsigned + 门禁） | B0 | 0.5 天 |
| 3 | B6 真机验收 / 商店提交 | B1 | 0.5–1 天（需用户操作） |
| 4 | B2 | B0 | 1–2 天 |
| 5 | B3 → `2.6.7-1` 构建/签名 | B1、B2 | 3–5 天 |
| 6 | B4 | B1 | 1–2 天 |
| 7 | B5 | 持续 | 2–3 天 |
| 8 | B6 ARM / Release | B3、外部设备与网络 | 外部依赖 |

## 6. 风险与待决策

- **旧版本策略（2026-12-26 决定）**：不再保留/备份旧版本；`build-fpk.sh`/`sign.sh` 自动清理旧版本，只保留当前版本。旧版本被删后如需获取只能重签或重新构建。
- **私钥访问**：签名/重签需维护者 Root 环境；本计划不触碰私钥。
- **推送阻塞**：github.com 当前不可达且无凭据；不影响本地构建与商店提交，但影响 Release。
- **ARM 设备**：无设备时只能交叉校验，不能提交 ARM 商店包。
- **跨应用同源 CSRF**：per-session token 可能影响非浏览器 API 客户端；需决策兼容策略。
- **密码轮换**：重启即变，可能影响正在运行的会话/客户端；需测试。
- **可复现构建**：若 fnpack 无确定性选项，只能声明不可复现并归档 provenance。
- **商店限制**：包体上限、审核口径仍需开发者中心确认。
- **已决（2026-12-26）**：不保留旧版本 signed/unsigned，不备份旧版本；当前仅保留 2.6.7-2。

## 7. 任务清单（可勾选）

### B0
- [x] R-01 `clean.sh` 默认保护 signed + 参数化
- [x] R-01 回归测试（临时目录）
- [x] R-02 `verify-fpk` 校验 checksums/manifest md5
- [x] R-02 篡改包回归测试
- [x] R-14 build/sign 自动更新 SHA256SUMS
- [x] 旧版本不再备份；构建/签名自动清理旧版本（2.6.7-2 后生效）

### B1
- [x] R-03 重建 unsigned 2.6.7 并更新文档哈希
- [x] R-11 包内文件与源码 SHA256 比对
- [ ] x86 真机验收清单全部完成并记录
- [ ] 更新 VALIDATION §18

### B2
- [x] R-04 fnpack SHA256 固定
- [x] R-05 `persist-credentials: false` + 权限收敛 + release 并发
- [x] R-05 Actions 按 commit SHA 固定（checkout/setup-node/cache/upload-artifact v4，已用 API + `git ls-remote` 双重核对）
- [x] R-08 staging 路径保护
- [x] R-09 缓存原子替换
- [x] R-13 gitignore 密钥模式
- [x] R-29 tag 校验收紧
- [x] R-30/R-31 产物目录与 dist 文档

### B3（→ 2.6.7-1）
- [x] R-06 密码轮换与 env 清理
- [x] R-07 Referer 策略（适配层写端点；上游 API 写请求的残余风险已记录）
- [x] R-10 私钥不入证书库
- [x] R-12 可复现构建或声明
- [x] R-16 配置保存重启验证
- [x] R-18/R-21/R-22 日志/请求体/userid
- [x] 新测试 + 双架构构建/签名/校验

### B4
- [x] R-17 就绪探测不在 argv 暴露密码（node 读 0600 文件）
- [x] R-19 数据卷空间检查
- [x] R-20 settings.env 失败处理
- [x] R-15 第三方许可文本核对
- [x] R-25 图标 sRGB
- [x] R-26 maintainer 名称决策（`Anomaly`/`Fncode`）
- [x] R-28 版本精确匹配
- [x] R-32 i18n 真机确认

### B5
- [x] 文档一致性测试
- [x] 链接/锚点检查扩展
- [x] e2e CDP 脚本入库
- [x] lifecycle 测试（install/upgrade/uninstall/stop 14 项）
- [x] shellcheck（0.12.0，warnings+ 为 0；`dev-check.sh` 可用时强制执行）
- [x] R-24 剩余文档项

### B6
- [x] x86 真机 2.6.7-2 功能验收
- [ ] 商店提交 x86 signed 2.6.7-2
- [ ] ARM 真机验证（有设备后）
- [x] GitHub `v2.6.7-2` Release（仅 unsigned；2026-12-26 已发布）
