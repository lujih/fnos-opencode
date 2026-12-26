# 发布流程（Releasing）

## 1. 版本约定

- **应用/FPK 版本号**（当前 **2.6.7-2**）：基线段必须等于上游 OpenCode 版本（2.6.7），由 `scripts/dev-check.sh` 与 `scripts/verify-fpk.sh` 校验；纯上游同步用 `X.Y.Z`，仅适配层修复用 `X.Y.Z-<build>`（飞牛文档允许 `x[.y[.z]][-build]`）。上游基线按架构记录于 `docs/upstream-baseline.json`，`manifest` changelog 与 `apps/opencode-fnos/app/server/BASELINE` 同步更新；
- **开发者 / 发布者**：`maintainer = Anomaly`，`maintainer_url` 指向开发者（上游）https://github.com/anomalyco/opencode；`distributor = Fncode`，`distributor_url` 指向发布者（本仓库）https://github.com/lujih/fnos-opencode；打包/上架时必须保持一致；
- **发布方式决策（2026-12-20）**：评估“启动器 + 运行期更新上游 runtime”方案后，确认继续采用**一包一版**（每次上游同步发布新 FPK）；启动器方案暂不实施；
- **版本历史**：1.0.20 → 2.0.0（OpenCode 2.6.x 基线）→ 2.0.1/2.0.2/2.0.3（同基线修复）→ 2.1.0（OpenCode 2.6.3 + x86/ARM64）→ 2.2.0（OpenCode 2.6.5 过渡构建，独立打包版本）→ 2.6.5（应用版本与上游版本对齐）→ 2.6.5-1（适配层安全/生命周期修复）→ 2.6.6（同步 OpenCode 2.6.6）→ 2.6.6-1/-2（网关诊断与 POST 同源修复）→ **2.6.7（同步 OpenCode 2.6.7）**；
- **仅适配层修复**：若 2.6.7 之后仅适配层需修复，使用 `2.6.7-1`、`2.6.7-2`…（基线段不变）；Release tag 为 `v2.6.7-1`。需在开发者中心验证该后缀可被接受（`fnpack` 已接受 `2.6.5-1`）；
- Git tag 与 FPK 版本对齐：`v<version>`（当前 `v2.6.7`）；`release.yml` 校验 tag 为 `v<upstream>` 或 `v<upstream>-<build>`。
- **GitHub Actions 自动打包**：push/PR 时 `ci.yml` 构建 x86/arm 两个 FPK（配置签名 secrets 且为 push 时可签名）并上传 artifact；tag 推送时 `release.yml` 构建、签名（如有 secrets）并发布 GitHub Release。

## 2. 发版前检查清单

1. 更新 `apps/opencode-fnos/manifest` 的 `version`（本次 2.6.7，基线段必须等于上游版本；同时核对 `maintainer`/`maintainer_url`/`distributor`/`distributor_url`）；
2. 更新 `apps/opencode-fnos/i18n/{zh-CN,en-US}` 的 `changelog`（必须引用实际变更）；
3. 更新 `CHANGELOG.md`、`README.md` 版本、`docs/STATUS.md`、`docs/STORE-SUBMISSION.md`（审核说明/签名包信息）；
4. 如行为变化：更新 `docs/VALIDATION.md`、必要时更新 `docs/ARCHITECTURE.md`/`docs/USER-GUIDE.md`；
5. 运行静态检查与构建：

```bash
./scripts/dev-check.sh
./scripts/fetch-upstream.sh 2.6.7 all              # 或使用 .cache/ 官方归档；校验归档+二进制 SHA256
./scripts/build-fpk.sh --arch all
bash sign-build/sign.sh                            # 默认 /root/developer.key；同时签 x86 与 arm
```

6. 校验签名包（`sign.sh` 会自动调用 `verify-fpk.sh`）：确认版本 2.6.7（基线段 = 上游 2.6.7）、x86 与 arm 两个包、`META-INF/{checksums.json,signature.json,developer.crt}`、manifest `platform` 与 `maintainer_url`/`distributor_url`、无 `server/ui`、对应架构二进制 SHA256 匹配、`x-fnos-adapter`/`session_asset` 存在且无旧凭据 shim（`nativeFetch`）；记录两个 SHA256；
7. 在真实 fnOS 上安装/升级并完成 [NEXT-STEPS.md](NEXT-STEPS.md) 的验收项（重点：使用 **Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+** 浏览器打开新 Rune UI（2.6.4+ 不再要求 JSPI）；2.5.1 设置迁移；跨地址同步）；
8. 提交并推送 `main`，创建并推送 tag：

```bash
git add -A && git commit -m "release: v2.6.7 (OpenCode 2.6.7)"
git tag -a v2.6.7 -m "v2.6.7 (OpenCode 2.6.7)"
git push origin main
git push origin v2.6.7
```

## 3. GitHub Release（自动化）

推送 `v*` tag（或手动触发 `release` workflow 并填 tag）后，`.github/workflows/release.yml` 会：

1. 下载并缓存 fnpack 1.3.3；
2. `fetch-upstream.sh 2.6.7 all` 下载并校验 OpenCode 官方归档（x86 + arm64）；
3. `build-fpk.sh --arch all` 构建 x86 与 arm 的 unsigned 包（**不下载源码/不构建 UI**，Rune UI 已内置于二进制）并跑上游一致性/产物门禁；
4. 若仓库配置了签名 secrets，则调用 `sign-build/sign.sh` 生成两个架构的签名包；否则发布 unsigned 包（仅测试用）；
5. 创建/更新 GitHub Release，上传两个 FPK 与唯一 `SHA256SUMS.txt`，自动生成 Release Notes。

### 需要的仓库 Secrets

| Secret | 内容 | 说明 |
| --- | --- | --- |
| `FNPACK_DEVELOPER_KEY` | fnOS 开发者私钥（PEM） | 仅维护者配置；**绝不要提交到仓库** |
| `FNPACK_DEVELOPER_CERT` | 对应开发者证书（PEM） | 与私钥配对；公开证书也随仓库 `sign-build/developer.crt` 提供 |

- 之前 v1.0.20 的 Release 曾同时包含旧签名包与 CI 产出的 unsigned 包（因当时未配置签名 secrets）。**当前决定不配置签名 secrets，Release 只提供 unsigned 测试包**；signed 包仅保留在本地 `sign-build/` 用于应用中心提交。
- 未配置 secrets 时 Release 仍会产出 unsigned 包（仅开发/测试）；**fnOS 应用中心上架必须使用 signed 包**。
- 私钥一旦泄露请立即在 fnOS 开发者中心吊销/更换，并删除/重发 Release。

### 手动发布（无 Actions 或 Actions 不可用时）

1. 本地按 §2 构建并签名，得到 `sign-build/opencode-fnos-x86-v2.6.7-oc-2.6.7-signed.fpk` 与 `sign-build/opencode-fnos-arm-v2.6.7-oc-2.6.7-signed.fpk`；
2. `sha256sum sign-build/opencode-fnos-{x86,arm}-v2.6.7-oc-2.6.7-signed.fpk > SHA256SUMS.txt`；
3. GitHub 仓库 Releases → Draft a new release → 选择/创建 tag `v2.6.7` → 上传两个 FPK 与 SHA256SUMS → Publish（旧版本 Release Notes 标注 superseded）。**按当前决定 Release 只保留 unsigned 测试包**，签名包留在本地用于商店提交；
4. 不要把大文件提交到 git（`.gitignore` 已忽略）。

> 之后发布请以**单一** `SHA256SUMS.txt` 为准；发布 v2.6.7 前请核对 Release 附件与本地签名的 SHA256。

## 4. fnOS 应用中心发布

1. 开发者中心 → 应用 `opencode-fnos` → 上传本地 **signed** FPK（x86 与 arm 分别提交/上传对应架构包；Release 只有 unsigned 测试包）→ 解析（确认版本 2.6.7、对应 platform、签名通过）；
2. 更新商店截图/文案；审核说明见 [STORE-SUBMISSION.md](STORE-SUBMISSION.md)（含 ≤500 字更新说明）；
3. 提交审核 → 通过 → 待发布 → **发布上线**；
4. 上线后真机复验升级路径（含 2.5.1 → 2.6.x 设置迁移）、新 Rune UI、浏览器兼容（2.6.4+ 更低版本要求）、多访问地址设置自动同步、会话媒体面板、长会话/子代理场景 Web UI 稳定性（2.6.3 崩溃修复）、中文文件、终端与模型配置；ARM 设备另需复验；
5. 注意：2.6.7 的 UI 由上游 2.6.7 提供；2.6.4+ 浏览器最低要求为 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI；设置同步/媒体已有本地验证；2.6.7 需真机复验 x86（升级、浏览器兼容、反向代理会话过期修复、设置/媒体）与 ARM 设备安装运行。

## 5. 发布后

- 核对 GitHub Release 附件与 SHA256SUMS；核对应用中心版本；
- 旧包清理：`build-fpk.sh`/`sign.sh` 成功后会通过 `scripts/prune-old-versions.sh` 自动清理旧版本（不再归档/备份旧版本）；也可手动 `./scripts/clean.sh`（默认保留 signed，`--prune-signed --yes` 删除旧 signed）；
- 在 `docs/STATUS.md`/`docs/NEXT-STEPS.md` 更新状态；
- 若用户反馈回归，优先按 [SUPPORT.md](../SUPPORT.md) 收集 diagnostics/日志（勿收集 API Key/个人路径）。

## 6. 仓库设置建议（维护者）

- Description：`OpenCode 的飞牛 fnOS 原生应用（非官方打包；同步上游 2.6.7；x86/ARM64）`；
- Topics：`opencode`、`fnos`、`fnos-app`、`fnos-nas`、`fpk`、`ai-coding-agent`；
- 开启 Issues、Discussions、Security Advisories；保护 `main`（PR + CI）；
- 配置上述签名 Secrets；发布后更新 About 链接到最新 Release/文档。
