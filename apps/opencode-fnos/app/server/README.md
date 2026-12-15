构建产物目录（仓库不保留大文件；二进制/UI 缓存位于 `sign-build/apps/opencode-fnos/app/server/`）：

- `opencode`：上游 release 二进制（`scripts/fetch-upstream.sh` 或从 sign-build 引导）
- `ui/`：`--base=/app/opencode-fnos/` 构建的 Web UI（`scripts/build-ui.sh` 或从 sign-build 引导）
- `gateway-proxy.mjs`：网关适配层（`packages/opencode-gateway/gateway-proxy.mjs`，构建时复制）
- `BASELINE`：上游版本；`UPSTREAM-INFO.json`：上游审计元数据（构建时生成）
- `ui/BUILD-INFO.json`：UI/二进制哈希与构建参数（`scripts/write-build-info.sh` 生成）

`scripts/build-fpk.sh` 在缺少 `opencode`/`ui` 时会自动从 `sign-build/apps/...` 复制并重新生成构建元数据。
