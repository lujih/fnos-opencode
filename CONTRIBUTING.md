# 参与贡献（Contributing）

感谢你有兴趣参与 **Fncode for OpenCode**！本项目是社区维护的非官方 fnOS 原生打包版，欢迎 Issue、PR、文档修正与真机验证反馈。

## 先读这三件事

1. **上游一致性绝对守则**：[UPSTREAM-INTEGRITY.md](docs/UPSTREAM-INTEGRITY.md)。不改 OpenCode 源码/二进制/数据库/UI 文件；仅保留两个已记录的打包/适配例外（上游运行时配置 `update:disable` + `experimental.session_asset`、网关 HTML 响应注入设置同步脚本）。2.6.1 起上游 Web UI（Rune）内置于二进制，由网关反代；2.6.3 起上游原生发送同源凭据（旧凭据 shim 已移除）；x86/arm 分架构打包。
2. **适配边界**：[ADAPTER-BOUNDARY.md](docs/ADAPTER-BOUNDARY.md)。改动应落在 `apps/opencode-fnos/`、`packages/opencode-gateway/`、`scripts/`、`docs/`。
3. **不提交敏感信息**：私钥、API Key、`/vol1` 个人文件、含个人路径/会话的截图、设置备份 JSON 都不要提交或贴到 Issue。

## 开发环境

- Linux x86_64（推荐 fnOS 或 Debian 系）；`bash`、`curl`、`tar`、`python3`、`openssl`
- Node.js 24+、`fnpack` 1.3.3（2.6.1 起无需 Bun/UI 构建；ARM64 包可交叉打包，但需 ARM 真机验证）
- 详细构建/联调步骤见 [DEVELOPMENT.md](docs/DEVELOPMENT.md)

## 本地检查

```bash
./scripts/dev-check.sh                    # shell/JSON/manifest/i18n 占位符/文档链接
node --check packages/opencode-gateway/gateway-proxy.mjs
./scripts/build-fpk.sh                    # 构建 + 上游一致性门禁 + verify-fpk
```

- 修改网关/脚本后再跑一次 `dev-check`；涉及构建/发布的改动请在 PR 中贴出构建与校验输出；
- 修改行为/修复 bug 时，请同步更新 [docs/VALIDATION.md](docs/VALIDATION.md) 或说明验证方式；
- 不要把构建产物（`app/server/opencode`、`app/server/opencode-arm`、`*.fpk`、`dist/`）提交到 git；2.6.1 起不存在 `app/server/ui`。

## 分支与提交

- 从 `main` 切分支：`feat/<slug>`、`fix/<slug>`、`docs/<slug>`；
- 提交信息建议遵循 Conventional Commits：`feat: ...`、`fix(1.0.x): ...`、`docs: ...`、`chore: ...`；
- 一个 PR 聚焦一件事；如涉及上游基线升级，请单独提交并附验证记录。

## Pull Request

- 填写 [PR 模板](.github/pull_request_template.md)；
- 确认 `git diff` 仅涉及允许清单内文件，且上游文件/二进制/UI 哈希未变化；
- 涉及真机行为的改动（升级、设置同步、终端、授权目录、应用中心、**新 UI 浏览器兼容性**）请说明是否已在真实 fnOS 验证；未验证请明确标注；
- 涉及签名/发布流程的改动，不要在任何地方写入真实私钥。

## 报告问题

- Bug / 功能建议：使用 [Issue 模板](https://github.com/lujih/fnos-opencode/issues/new/choose)；
- 安全问题：**不要公开开 Issue**，按 [SECURITY.md](SECURITY.md) 私下报告；
- 安装/配置咨询：见 [SUPPORT.md](SUPPORT.md) 与 [USER-GUIDE.md](docs/USER-GUIDE.md)。

## 行为准则

参与本项目即表示同意遵守 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)。

## 许可

提交贡献即表示你同意以 [MIT](LICENSE) 许可发布你的贡献；第三方组件许可见 [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)。
