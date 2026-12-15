# 发布流程（Releasing）

## 1. 版本约定

- FPK 版本独立三段式（当前 `1.0.20`）；上游 OpenCode 基线记录在 `manifest`、`docs/upstream-baseline.json`、`apps/opencode-fnos/app/server/BASELINE`；
- 上游基线变更（如 2.5.x→2.6.x）按 major 处理，需重新验证并更新 `docs/upstream-baseline.json` 的二进制 SHA256 与 `docs/UPSTREAM-INTEGRITY.md` 证据；
- Git tag 与 FPK 版本对齐：`v<version>`。

## 2. 发版前检查清单

1. 更新 `apps/opencode-fnos/manifest` 的 `version`；
2. 更新 `apps/opencode-fnos/i18n/{zh-CN,en-US}` 的 `changelog`（必须引用实际变更）；
3. 更新 `CHANGELOG.md`、`README.md` 版本、`docs/STATUS.md`、`docs/STORE-SUBMISSION.md`（审核说明/签名包信息）；
4. 如行为变更：更新 `docs/VALIDATION.md`；
5. 运行：

```bash
./scripts/dev-check.sh
./scripts/build-fpk.sh
bash sign-build/sign.sh /path/to/developer.key   # 或 root: bash sign-build/sign.sh
```

6. 校验签名包：文件/版本/x86/META-INF/checksums；记录 SHA256；
7. 在真实 fnOS 上安装/升级并完成 [NEXT-STEPS.md](NEXT-STEPS.md) 的验收项；
8. 提交并推送 `main`，创建并推送 tag：`git tag -a v1.0.20 -m "v1.0.20" && git push origin main --tags`。

## 3. GitHub Release（自动化）

推送 `v*` tag（或手动触发 `release` workflow 并填 tag）后，`.github/workflows/release.yml` 会：

1. 下载 fnpack 1.3.3 并缓存；
2. `fetch-upstream.sh` 下载并校验 OpenCode 二进制；
3. `fetch-upstream-source.sh` + `build-ui.sh` 构建官方 UI；
4. `build-fpk.sh` 构建 unsigned 包并跑一致性/产物门禁；
5. 若仓库配置了签名 secrets，则调用 `sign-build/sign.sh` 生成签名包；否则发布 unsigned 包（仅测试用）；
6. 创建/更新 GitHub Release，上传 FPK 与 `release-SHA256SUMS.txt`，并自动生成 Release Notes。

### 需要配置的仓库 Secrets

| Secret | 内容 | 说明 |
| --- | --- | --- |
| `FNPACK_DEVELOPER_KEY` | fnOS 开发者私钥（PEM） | 仅维护者配置；**绝不要提交到仓库**；建议限制仓库权限 |
| `FNPACK_DEVELOPER_CERT` | 对应开发者证书（PEM） | 与私钥配对；公开证书也随仓库 `sign-build/developer.crt` 提供 |

- 未配置 secrets 时 Release 仍会产出 unsigned 包（用于开发者/社区测试）；**fnOS 应用中心上架必须使用 signed 包**；
- 私钥一旦泄露请立即在 fnOS 开发者中心吊销/更换，并删除/重发 Release。

### 手动发布（无 Actions 或 Actions 不可用时）

1. 本地按 §2 构建并签名，得到 `sign-build/opencode-fnos-x86-v<ver>-oc-2.5.1-signed.fpk`；
2. `sha256sum` 生成 `SHA256SUMS.txt`；
3. 在 GitHub 仓库 Releases → Draft a new release → 选择/创建 tag → 上传 FPK 与 SHA256SUMS → Publish；
4. 不要把大文件提交到 git（`.gitignore` 已忽略）。

## 4. fnOS 应用中心发布

1. 开发者中心 → 应用 `opencode-fnos` → 上传 Release 中的 **signed** FPK → 解析（确认版本/x86/签名）；
2. 更新商店截图/文案；审核说明见 [STORE-SUBMISSION.md](STORE-SUBMISSION.md)；
3. 提交审核 → 通过 → 待发布 → **发布上线**；
4. 上线后真机复验升级路径、设置自动同步、中文文件、终端与模型配置。

## 5. 发布后

- 核对 GitHub Release 附件与 SHA256；核对应用中心版本；
- 旧包清理：`./scripts/clean.sh`（只保留当前版本）；
- 在 `docs/STATUS.md`/`NEXT-STEPS.md` 更新状态；
- 若用户反馈回归，优先按 [SUPPORT.md](../SUPPORT.md) 收集 diagnostics/日志。

## 6. 仓库设置建议（维护者）

- Description：`OpenCode 的飞牛 fnOS 原生应用（非官方打包）`；
- Topics：`opencode`、`fnos`、`fnos-app`、`fnos-nas`、`fpk`、`ai-coding-agent`；
- 开启 Issues、Discussions、Security Advisories；保护 `main`（PR + CI）；
- 配置上述签名 Secrets；发布后可在 About 中链接最新 Release / 文档。
