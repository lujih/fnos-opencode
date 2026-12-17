构建产物目录（仓库不保留大文件；二进制缓存位于 `sign-build/apps/opencode-fnos/app/server/`）：

- `opencode`：上游 OpenCode 2.6.1 二进制（`scripts/fetch-upstream.sh` 或从 sign-build 引导）；**自带 Rune Web UI**，包内不再包含静态 UI；
- `gateway-proxy.mjs`：网关适配层（`packages/opencode-gateway/gateway-proxy.mjs`，构建时复制）；
- `BASELINE`：上游版本（2.6.1）；`UPSTREAM-INFO.json`：上游一致性审计元数据（构建时由 baseline 生成）。

`scripts/build-fpk.sh` 在缺少 `opencode` 时会自动从 `sign-build/apps/...` 复制并重新生成 `UPSTREAM-INFO.json`。
