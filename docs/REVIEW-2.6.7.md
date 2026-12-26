# v2.6.7 全面审查报告

> **审查记录（历史）**：本报告为 2026-12-23 审查时点结论；所列问题已在 2.6.7-1/2.6.7-2 中逐项修复。当前状态见 [STATUS.md](STATUS.md) 与 [VALIDATION.md](VALIDATION.md) §20。

> 审查日期：2026-12-23 · 审查对象：`/vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode`
> 代码版本：`2.6.7` / 上游 OpenCode `2.6.7`（x86 + ARM64 分架构）；代码自 `c1190a8` 起未变，文档含 `d7e2523` 修正
> 规范基准：飞牛开发者文档全文 `llms-full.txt`（5644 行，只读副本）；上游基准：OpenCode v2.6.7 官方二进制、GitHub Release 元数据与 [opencode.ai/docs](https://opencode.ai/docs/)
> 方式：只读审查 + 本机实测（隔离临时目录、官方二进制 CLI/API 探针、FPK 解包校验）；并行的飞牛规范、供应链、文档审查结论已逐条复核后合入本报告

## 1. 结论摘要

**总评：有条件通过。** 未发现 P0 阻断级问题，也未发现已发生的密钥泄露或上游二进制篡改。上游来源、架构映射、版本链、非 root 运行、统一网关接入和签名包内部哈希均正确。

**必须先修的两项 P1：**

1. `scripts/clean.sh` 的默认行为会**永久删除不可再生的历史签名包**（2.6.5/2.6.6 x86+arm）；当 `manifest` 缺少 `version` 行时，连当前 2.6.7 签名包也会被删除并返回 0。
2. `scripts/verify-fpk.sh --require-signature` **只检查签名文件是否存在，不验签、不校验 `checksums.json`**；实测把 `cmd/config_init` 篡改后重新打包，脚本仍输出 `[verify] ok` 并返回 0。

其余主要集中在：构建不可复现、CI 供应链（fnpack 未校验哈希、Actions 未按 SHA 固定、token 持久化）、缓存与销毁顺序、文档/测试门禁覆盖不足。**当前不应运行 `clean.sh`。**

**统计**：P0 × 0 · P1 × 2 · P2 × 14 · P3 × 16（已合并重复项）。

## 2. 分级问题表

### P1（发布前必须修）

| ID | 位置 | 问题 | 证据与影响 | 建议 |
| --- | --- | --- | --- | --- |
| R-01 | [clean.sh:6](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/scripts/clean.sh#L6>)、[:12-25](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/scripts/clean.sh#L12-L25>) | 默认只保留“当前版本”命名的包，会删除历史 signed 包；`VER` 为空时不校验 | 在临时目录按真实文件名模拟：正常运行时删除 2.6.5/2.6.6 的 4 个 signed 包（以及非当前版本的 unsigned）；删除 manifest 的 version 行后，2.6.7 signed/unsigned 全部被删且 `rc=0`。私钥仅在 `/root/developer.key`，删除后不可再生 | 默认**绝不删除 signed**；新增显式 `--prune-signed` 并二次确认；`[ -n "$VER" ]` 失败即退出；删除前先归档并更新 `SHA256SUMS.txt` |
| R-02 | [verify-fpk.sh:71-78](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/scripts/verify-fpk.sh#L71-L78>) | `--require-signature` 仅检查 `META-INF/{signature.json,checksums.json,developer.crt}` 存在 | 篡改 `cmd/config_init` 后重新打包，脚本仍 `[verify] signed package` / `[verify] ok` / `rc=0`（原包 `a89c4ee1…`） | 解析 `checksums.json` 并对每个成员做 SHA256；断言 `manifest.checksum == md5(app.tgz)`；验签或明确标注本地无法验签、以商店解析为准 |

### P2（应修）

| ID | 位置 | 问题 | 证据与影响 | 建议 |
| --- | --- | --- | --- | --- |
| R-03 | `dist/*v2.6.7*unsigned.fpk` | 现有 unsigned 2.6.7 不是由当前 HEAD 构建 | 解包 `server/README.md` 仍写 OpenCode 2.6.6 / BASELINE 2.6.6；`UPSTREAM-INFO.ui.verified` 缺少 baseline 已有的 UI 验证文案；signed 包正常 | 从 HEAD 重建 unsigned 并更新 `SHA256SUMS.txt` 与文档哈希；重建前不得作为 2.6.7 证据 |
| R-04 | [ci.yml:71-90](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/.github/workflows/ci.yml#L71-L90>)、[release.yml:60-79](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/.github/workflows/release.yml#L60-L79>) | fnpack 从网络下载/缓存恢复后以 root 执行，无 SHA256 固定 | 下载源或 Actions cache 被投毒 → runner 上 root 代码执行；release 同时持有签名私钥 | 在仓库固定 `fnpack-1.3.3-linux-amd64` 的 SHA256，下载/恢复后强制校验，再 `sudo` 安装 |
| R-05 | [ci.yml:35](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/.github/workflows/ci.yml#L35>)、[release.yml:23](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/.github/workflows/release.yml#L23>) | `actions/checkout` 默认持久化 `GITHUB_TOKEN`，随后执行未校验的 fnpack；Actions 按 tag 而非 SHA 固定；release 全流程 `contents: write` | 供应链攻击可读取 token；release 权限过宽 | `persist-credentials: false`；Actions 固定到 commit SHA；写权限只给发布 step/job |
| R-06 | [gateway-proxy.mjs:1139-1145](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/packages/opencode-gateway/gateway-proxy.mjs#L1139-L1145>) | 上游子进程继承全部环境，并额外注入 `OPENCODE_PASSWORD` | 该变量会传给 OpenCode 派生的工具、MCP、终端与 shell 子进程；密码长期不变，可被 AI/插件读取并外发 | 每次启动生成短期随机密码并重启后轮换；或仅通过受限 fd/文件传递；清理 `GATEWAY_*`、`OPENCODE_PASSWORD_FILE` 等无关变量 |
| R-07 | [gateway-proxy.mjs:462-499](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/packages/opencode-gateway/gateway-proxy.mjs#L462-L499>) | fnOS 所有应用共享同一 Web origin，`Sec-Fetch-Site: same-origin` 无法区分“本应用页面”与“另一个 fnOS 应用页面” | 同一 NAS 上另一个应用（或被其利用的 XSS）可向 `/app/opencode-fnos/api/*` 发同源写请求；`X-Fnos-Adapter` 不是秘密，同源 JS 也能设置 | 平台层隔离；应用层可加 per-session token（注入脚本生成、服务端校验），或校验 Referer 路径并拒绝无 Referer 的同源写请求 |
| R-08 | [stage-app.sh:20](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/scripts/stage-app.sh#L20>) | `rm -rf "$DEST"` 无路径保护 | 传入 `/`、`.`、`$HOME`、仓库根或 SRC 子目录会递归删除/自我递归 | 拒绝空/根/HOME/仓库根/SRC 内部路径；要求 DEST 位于 `mktemp -d` 下 |
| R-09 | [fetch-upstream.sh:44-50](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/scripts/fetch-upstream.sh#L44-L50>) | 缓存哈希不匹配时先 `rm -f` 再下载；缓存文件名不随版本变化 | 下载失败/离线时旧归档已被销毁；升级 baseline 会覆盖上一版唯一缓存 | 先下载到临时文件、校验成功后再原子替换；按版本分目录保留旧归档 |
| R-10 | [sign.sh:32-34](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh#L32-L34>) | `fnpack cert import` 把私钥持久写入 fnpack 证书库 | 私钥在 `/root/developer.key` 之外多一份副本，扩大泄露面 | 改用 `fnpack build --key --cert`；或签名后清除证书库；校验 key 权限 ≤ 0600 |
| R-11 | [verify-fpk.sh:30-60](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/scripts/verify-fpk.sh#L30-L60>) | 只检查成员名与 gateway 特征字符串，不比较包内文件与仓库源码哈希 | 保留特征字符串的后门 gateway 也能通过（叠加 R-02） | 比较包内 `gateway-proxy.mjs`、`cmd/*`、`wizard/*`、`i18n/*` 与仓库源的 SHA256 |
| R-12 | [stage-app.sh:47](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/scripts/stage-app.sh#L47>) | 构建不可复现：`builtAt` 取当前时间，tar 成员 mtime 为构建时刻，fnpack 无确定性参数 | 同版本 signed 与 unsigned 的 `app.tgz` 内容仅 `builtAt`/`ui.verified` 与 mtime 不同，大小也不同（132,056,083 vs 132,056,939 B）；无法证明 signed = unsigned + 签名 | 使用 `SOURCE_DATE_EPOCH` 与固定 `builtAt`；若 fnpack 不支持，明确声明不可复现并长期归档 signed 包与 provenance |
| R-13 | [.gitignore](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/.gitignore>) | 未忽略 `*.key`、`*.pem`、`developer.key`、`.env*` | 维护者把私钥放进仓库时可能误提交（当前未发现泄露） | 增加上述规则 |
| R-14 | [build-fpk.sh](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/scripts/build-fpk.sh>)、[sign.sh:49](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh#L49>) | `SHA256SUMS.txt` 只由 `clean.sh` 重写；build/sign 不更新 | 新构建后校验和立即过期，而唯一更新入口是会删包的脚本 | build/sign 结束时以裸文件名重写各自的 `SHA256SUMS.txt` |
| R-15 | [THIRD-PARTY-NOTICES.md:8-11](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/THIRD-PARTY-NOTICES.md#L8-L11>) | 内嵌第三方组件只列名，未随包提供完整许可文本/版权行（Bun、ripgrep、node-pty、tree-sitter 等） | 仅含 Apache-2.0 与 OpenCode MIT 全文；MIT 等许可要求随分发保留声明 | 核对上游二进制内是否已含 notices；缺失则补齐全文与版权行 |
| R-16 | [config_callback:19-21](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/apps/opencode-fnos/cmd/config_callback#L19-L21>) | 依赖“fnOS 保存设置后会自动重启应用”，该行为未在提供的文档中承诺 | 若不重启，授权目录等配置不生效；代码注释与向导文案均作此断言 | 在真机验证；不重启则提供明确的手动重启提示或幂等重启 |

### P3（低风险/改进）

| ID | 位置 | 问题 | 建议 |
| --- | --- | --- | --- |
| R-17 | [main:199](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/apps/opencode-fnos/cmd/main#L199>) | 服务密码出现在 `curl -u` argv，本机其他用户短暂可从 `/proc/<pid>/cmdline` 读取 | 改用 0600 netrc/curl 配置文件 |
| R-18 | [gateway-proxy.mjs:1189-1203](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/packages/opencode-gateway/gateway-proxy.mjs#L1189-L1203>) | 上游 stdout/stderr 原样写入日志，可能含密钥/敏感内容 | 脱敏常见 token/key 模式；文档说明日志敏感性 |
| R-19 | [install_init:4-5](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/apps/opencode-fnos/cmd/install_init#L4-L5>) | 只检查 target 卷空间；两个变量为空时回退 `/tmp` 可能误判 | 数据卷也检查；无路径时明确失败并写 `TRIM_TEMP_LOGFILE` |
| R-20 | [upgrade_callback:27](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/apps/opencode-fnos/cmd/upgrade_callback#L27>) | 写 `settings.env` 未检查失败 | 失败写日志与 `TRIM_TEMP_LOGFILE` 并非零退出 |
| R-21 | [gateway-proxy.mjs:651-682](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/packages/opencode-gateway/gateway-proxy.mjs#L651-L682>) | 超过 1 MB 的设置请求被拒绝后未销毁/排空连接 | `req.destroy()` 并返回 413 |
| R-22 | [gateway-proxy.mjs:599-603](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/packages/opencode-gateway/gateway-proxy.mjs#L599-L603>) | 缺少 `X-Trim-Userid` 时回退到共享的 `default` 快照 | 缺失身份头时拒绝设置同步，而不是共享 |
| R-23 | [dev-check.sh:78](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/scripts/dev-check.sh#L78>) | 文档链接检查只覆盖 `docs/*.md` + `README.md`，且丢弃锚点；无 shell/构建脚本测试；`tests/e2e/` 为空 | 扩展到全部跟踪 Markdown 并校验锚点；提交可复跑的 CDP 回归脚本；加 shellcheck |
| R-24 | [CHANGELOG.md](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/CHANGELOG.md>)、[UPSTREAM-INTEGRITY.md:22-50](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/docs/UPSTREAM-INTEGRITY.md#L22-L50>)、[README.md:52-53](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/README.md#L52-L53>) | 未发布版本的 Release 链接会 404；baseline JSON 手工复制易漂移；能力表混用上游版本与应用版本 | 未发布版本改纯文本；内嵌 JSON 改为链接/脚本生成；版本标签注明“上游/应用” |
| R-25 | [ICON.PNG](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/apps/opencode-fnos/ICON.PNG>) | PNG 无 sRGB/iCCP 色彩块（尺寸、体积合规） | 导出时嵌入 sRGB profile |
| R-26 | [manifest:8-11](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/apps/opencode-fnos/manifest#L8-L11>) | `maintainer`/`distributor` 填的是仓库 slug，文档要求团队/开发者名称 | 名称用团队名，URL 保留仓库地址 |
| R-27 | [wizard/install](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/apps/opencode-fnos/wizard/install>) | 安装向导只有 tips、不收集任何值 | 可保留；或把说明移到 desc/README |
| R-28 | [verify-upstream-integrity.sh:38](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/scripts/verify-upstream-integrity.sh#L38>) | 版本用子串匹配，`v2.6.70`/`v2.6.7-rc` 也会通过 | 精确比较 `opencode v<version>` |
| R-29 | [release.yml:38-49](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/.github/workflows/release.yml#L38-L49>) | tag 只校验上游前缀；`workflow_dispatch` 未确认 tag 指向 HEAD；secrets 存在时会发 signed，与“Release 只发 unsigned”的文档策略不一致 | 校验 `refs/tags/$TAG` 与 HEAD；要求 tag = manifest 完整版本；统一策略 |
| R-30 | [.cache](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/.cache>)、[sign-build](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build>) | `.cache` 归档属 `cszx:Users` 0700；`sign-build` 目录属当前用户，root 拥有的签名包可被删除；`developer.crt` 0755 | 统一属主与权限；签名包放入受保护目录并离机备份 |
| R-31 | [.gitignore:2](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/.gitignore#L2>) | `dist/` 整体忽略，`dist/README.md` 无法跟踪，清理即丢失 | `!dist/README.md` 或移到 `docs/` |
| R-32 | [config_callback](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/apps/opencode-fnos/cmd/config_callback>)、[i18n](</vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/apps/opencode-fnos/i18n/zh-CN>) | i18n 占位符由 fnOS 哪一层替换未能从文档确认（包内 manifest 仍为字面量） | 真机确认应用中心/向导显示本地化文本；若不解析则内联默认文案 |

## 3. 已核对通过的关键控制项

- **上游来源**：GitHub v2.6.7 资产 digest 与 `.cache` 归档、`docs/upstream-baseline.json` 完全一致（x86 `528ca8f3…` / 129,773,307 B；arm64 `0dfa90d9…` / 127,608,651 B）；归档内二进制、`app/server` 二进制与 FPK 内二进制三处哈希一致（x86 `e92f7128…`；arm `1eeba81d…`），架构映射正确。
- **无源码修改**：无 `.patch`/`.diff`，`packages/` 仅本项目 gateway；两个打包例外（`update:"disable"` + `experimental.session_asset`）均为上游支持项。实测 2.6.7 启动无配置告警；资产接口对未知会话在未启用 `session_asset` 时返回 **503**、启用后返回 **404**。
- **真机**：x86 真机已于 2026-12-23 安装并运行 **2.6.7**（`server/BASELINE=2.6.7`，进程二进制 `opencode v2.6.7`）；功能验收清单仍待逐项完成。
- **非 root 与网关**：`config/privilege` 为 `run-as: package`；实测网关与上游均以 `opencode-fnos` 运行。`app/ui/config` 的 `gatewayPrefix=/app/opencode-fnos`、`gatewaySocket=app.sock`、`type=iframe`、`allUsers=false` + `accessPerm=readonly` 与飞牛文档的“仅管理员可见”写法一致；socket 位于 `TRIM_APPDEST`，实测 `srwx------`。
- **生命周期**：`cmd/main` 的 `start/stop/status` 与退出码 0/1/3 符合文档；启动有 60 秒就绪检查、失败写 `TRIM_TEMP_LOGFILE`；PID/socket/端口清理有身份校验；升级备份 DB + etc，卸载 keep/remove 尊重用户选择。
- **Manifest/依赖/平台**：`nodejs_v24` 依赖、`os_min_version=1.2.1202`、`checkport=false`（不监听固定端口）、`ctl_stop=true`、`disable_authorization_path=false` 均有文档依据；x86/arm 包分别只含对应架构二进制。
- **上游实测**：`opencode serve --hostname --port` 可用，`OPENCODE_PASSWORD` 生效（无认证/wrong auth 均 401，正确认证 200）；`/api/info` 返回 `version=2.6.7`；SQLite 位于 `$XDG_DATA_HOME/opencode/opencode.db`，与 `upgrade_init` 备份路径一致；`/api/experimental/session/{id}/asset` 存在（共 174 个 API 路径）。
- **签名与产物**：2.6.7 signed x86 `a89c4ee1…` / arm `f5c57dda…` 均通过 `verify-fpk --require-signature`；包内 `checksums.json` 22/22 与内容一致，`manifest.checksum = md5(app.tgz)`，证书与 `developer.crt` 匹配。**注意**：这是本次人工核验的结果，脚本本身并不做这些检查（R-02）。
- **测试与 UI**：14/14 网关集成测试通过；Chromium 1255 双 origin 回归 A 64 / B 56 个应用请求，无 4xx/5xx、0 console 错误，设置同步 `applied=true`。

## 4. 文档与测试维护

本次审查同时修正了已确认的文档问题（提交 `d7e2523`）：2.6.7 签名/真机状态、STORE-SUBMISSION 的版本与审核说明（现 490 字符含换行，严格 ≤500）、FAQ 锚点、Chromium 版本、发布策略、图标路径、隐私声明时效、测试数量归属，并把 `ADAPTER-REVIEW` §7–§14 标为历史（过期审查文档已于 2026-12-26 清理）。

仍建议：
- 增加“文档一致性测试”：manifest/baseline/i18n changelog/CHANGELOG/包内元数据版本与哈希前缀自动比对；
- 把文档链接检查扩展到全部跟踪 Markdown 并校验锚点；
- 将 Chromium 双 origin 回归脚本提交到 `tests/e2e/`，使 UI 结论可复跑；
- 为 `cmd/*` 生命周期脚本增加最小集成测试（端口回退、PID 不匹配不 kill、卸载清理、升级备份）。

## 5. 建议处理顺序

1. **立即**：停止使用 `clean.sh`；修复 R-01、R-02、R-14；从 HEAD 重建 R-03 的 unsigned 产物并更新校验和。
2. **发布前**：完成 x86 真机 2.6.7 功能验收；修复 R-04、R-05、R-08、R-09、R-13。
3. **下一适配版本**：R-06、R-07、R-10、R-11、R-12、R-16；其余 P3 按节奏处理。
4. ARM 包在 ARM 真机验证前不得提交应用中心。

## 6. 审查方法与可复现证据

- 飞牛规范：全文 5644 行，分段读完；关键条款在报告中以行号引用。
- 上游：以 v2.6.7 官方二进制在 `env -i` 隔离目录中实测 CLI/API/DB 路径（未改上游文件）；GitHub Release API 独立核对资产 digest。
- 打包：解包 signed/unsigned FPK，比对成员、哈希、`checksums.json`；在临时目录构造篡改包复现 R-02；在临时目录模拟 `clean.sh` 复现 R-01（未触碰真实签名包）。
- 并行子审查（飞牛规范、供应链/构建、文档/测试）结论均经本报告作者复核；网关子审查因运行失败，由作者逐段通读 `gateway-proxy.mjs`（1527 行）完成。
