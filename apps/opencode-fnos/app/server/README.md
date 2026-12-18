# app/server（打包内容）

本目录在 FPK 中包含：

- `opencode`：上游 OpenCode 2.6.3 二进制（**按架构 staging**：x86 或 arm64；`platform` 写入包内 manifest 的 x86/arm）；**自带 Rune Web UI**，包内不再包含静态 UI；
- `gateway-proxy.mjs`：本项目 fnOS 网关适配层（staging 时从 `packages/opencode-gateway/` 复制）；
- `UPSTREAM-INFO.json`：staging 时生成（含 arch/platform、归档与二进制 SHA256、ui 模式、版本；仓库不再跟踪）；
- `BASELINE`：上游版本号（当前 `2.6.3`）。

仓库源目录仅保留跟踪的 `README.md` 与 `BASELINE`；`opencode`（x86）、`opencode-arm`（arm64）、`gateway-proxy.mjs`、`UPSTREAM-INFO.json` 均为忽略的构建输入/生成物。获取二进制：`./scripts/fetch-upstream.sh 2.6.3 all`（优先校验 `.cache/` 官方归档）。
