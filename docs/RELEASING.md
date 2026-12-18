# 发布流程（Releasing）

## 1. 版本约定

- FPK 版本独立三段式（当前 **2.0.3**）；上游 OpenCode 基线（当前 **2.6.1**）记录在 `manifest` desc/changelog、`docs/upstream-baseline.json`、`apps/opencode-fnos/app/server/BASELINE`；
- 上游基线重大变化（如 2.5.x → 2.6.x）按 **major** 处理（1.0.20 → 2.0.0）；同基线内修复按 patch（2.0.0 → 2.0.1：fnOS 网关同源凭据修复；2.0.1 → 2.0.2：fnOS 网关 Host 改写导致设置保存被误拒的修复；2.0.2 → 2.0.3：启用上游 `experimental.session_asset` 修复会话媒体面板）；
- Git tag 与 FPK 版本对齐：`v<version>`（当前 `v2.0.3`）。

## 2. 发版前检查清单

1. 更新 `apps/opencode-fnos/manifest` 的 `version`（本次 2.0.3）；
2. 更新 `apps/opencode-fnos/i18n/{zh-CN,en-US}` 的 `changelog`（必须引用实际变更）；
3. 更新 `CHANGELOG.md`、`README.md` 版本、`docs/STATUS.md`、`docs/STORE-SUBMISSION.md`（审核说明/签名包信息）；
4. 如行为变化：更新 `docs/VALIDATION.md`、必要时更新 `docs/ARCHITECTURE.md`/`docs/USER-GUIDE.md`；
5. 运行静态检查与构建：

```bash
./scripts/dev-check.sh
./scripts/fetch-upstream.sh 2.6.1 x64-baseline     # 仅当需要重新获取二进制
./scripts/build-fpk.sh
bash sign-build/sign.sh /path/to/developer.key     # 或 Root 终端直接 bash sign-build/sign.sh
```

6. 校验签名包（`sign.sh` 会自动调用 `verify-fpk.sh`）：确认版本 2.0.3、x86、`META-INF/{checksums.json,signature.json,cert}`、无 `server/ui`、二进制 SHA256 匹配、`FNOS_UI_CREDENTIAL_SHIM`、`x-fnos-adapter`、`session_asset` 存在；记录 SHA256；
7. 在真实 fnOS 上安装/升级并完成 [NEXT-STEPS.md](NEXT-STEPS.md) 的验收项（重点：**使用支持 JSPI 的浏览器**打开新 Rune UI；2.5.1 设置迁移；跨地址同步）；
8. 提交并推送 `main`，创建并推送 tag：

```bash
git add -A && git commit -m "release: v2.0.3 (OpenCode 2.6.1; session_asset media fix)"
git tag -a v2.0.3 -m "v2.0.3 (OpenCode 2.6.1)"
git push origin main
git push origin v2.0.3
```

## 3. GitHub Release（自动化）

推送 `v*` tag（或手动触发 `release` workflow 并填 tag）后，`.github/workflows/release.yml` 会：

1. 下载并缓存 fnpack 1.3.3；
2. `fetch-upstream.sh 2.6.1 x64-baseline` 下载并校验 OpenCode 官方归档；
3. `build-fpk.sh` 构建 unsigned 包（**不再下载源码/构建 UI**，2.6.1 的 Rune UI 已内置于二进制）并跑上游一致性/产物门禁；
4. 若仓库配置了签名 secrets，则调用 `sign-build/sign.sh` 生成签名包；否则发布 unsigned 包（仅测试用）；
5. 创建/更新 GitHub Release，上传 FPK 与唯一 `SHA256SUMS.txt`，自动生成 Release Notes。

### 需要的仓库 Secrets

| Secret | 内容 | 说明 |
| --- | --- | --- |
| `FNPACK_DEVELOPER_KEY` | fnOS 开发者私钥（PEM） | 仅维护者配置；**绝不要提交到仓库** |
| `FNPACK_DEVELOPER_CERT` | 对应开发者证书（PEM） | 与私钥配对；公开证书也随仓库 `sign-build/developer.crt` 提供 |

- 之前 v1.0.20 的 Release 曾同时包含旧签名包与 CI 产出的 unsigned 包（因当时未配置签名 secrets）；发布 v2.0.3 前建议确认 Secrets 已配置，或手动上传本地签名包。
- 未配置 secrets 时 Release 仍会产出 unsigned 包（仅开发/测试）；**fnOS 应用中心上架必须使用 signed 包**。
- 私钥一旦泄露请立即在 fnOS 开发者中心吊销/更换，并删除/重发 Release。

### 手动发布（无 Actions 或 Actions 不可用时）

1. 本地按 §2 构建并签名，得到 `sign-build/opencode-fnos-x86-v2.0.3-oc-2.6.1-signed.fpk`；
2. `sha256sum sign-build/opencode-fnos-x86-v2.0.3-oc-2.6.1-signed.fpk > SHA256SUMS.txt`；
3. GitHub 仓库 Releases → Draft a new release → 选择/创建 tag `v2.0.3` → 上传 FPK 与 SHA256SUMS → Publish（v2.0.0/2.0.1/2.0.2 已有真机问题，Release Notes 标注 superseded）；
4. 不要把大文件提交到 git（`.gitignore` 已忽略）。

> 之后发布请以**单一** `SHA256SUMS.txt` 为准；本次发布 v2.0.3 前请核对 Release 附件与本地签名的 SHA256。

## 4. fnOS 应用中心发布

1. 开发者中心 → 应用 `opencode-fnos` → 上传 Release 中的 **signed** FPK → 解析（确认版本 2.0.3、x86、签名通过）；
2. 更新商店截图/文案；审核说明见 [STORE-SUBMISSION.md](STORE-SUBMISSION.md)（含 ≤500 字更新说明）；
3. 提交审核 → 通过 → 待发布 → **发布上线**；
4. 上线后真机复验升级路径（含 2.5.1 → 2.6.1 设置迁移）、新 Rune UI、多访问地址设置自动同步（2.0.2）、**会话媒体面板（2.0.3，session_asset）**、中文文件、终端与模型配置；
5. 注意：2.0.3 的 UI 由上游 2.6.1 提供，用户需要支持 JSPI 的现代浏览器（Chrome/Edge 137+、Firefox 153+、Safari 27+）；2.0.2 设置跨地址同步已在真机验证；2.0.3 的 `session_asset` 已在本地 API/网关验证，需真机复验会话媒体面板。

## 5. 发布后

- 核对 GitHub Release 附件与 SHA256SUMS；核对应用中心版本；
- 旧包清理：`./scripts/clean.sh`（只保留当前版本）；
- 在 `docs/STATUS.md`/`docs/NEXT-STEPS.md` 更新状态；
- 若用户反馈回归，优先按 [SUPPORT.md](../SUPPORT.md) 收集 diagnostics/日志（勿收集 API Key/个人路径）。

## 6. 仓库设置建议（维护者）

- Description：`OpenCode 的飞牛 fnOS 原生应用（非官方打包；同步上游 2.6.1）`；
- Topics：`opencode`、`fnos`、`fnos-app`、`fnos-nas`、`fpk`、`ai-coding-agent`；
- 开启 Issues、Discussions、Security Advisories；保护 `main`（PR + CI）；
- 配置上述签名 Secrets；发布后更新 About 链接到最新 Release/文档。
