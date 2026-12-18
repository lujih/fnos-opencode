# 上游一致性绝对守则（UPSTREAM-INTEGRITY）

> **绝对守则**：打包内容中的 OpenCode 必须与上游 <https://github.com/anomalyco/opencode> **完全一致**；
> **不修改 OpenCode 任何代码/二进制/数据库/UI 文件**；本项目仅把它打包为飞牛 fnOS 原生应用，并遵守飞牛开发文档规范。

## 1. 适用范围

| 层 | 归属 | 允许的适配 |
| --- | --- | --- |
| OpenCode CLI/Server 二进制 | 上游 Release | **原样使用**；同时校验官方归档 SHA256、二进制 SHA256 与版本；不解包改二进制、不 strip、不打补丁 |
| OpenCode Web UI（2.6.1 起 Rune/Wasm） | 上游二进制内置 | **由 `opencode serve` 原样提供**；网关按 `/app/opencode-fnos` 前缀反代；不再构建/打包静态 UI、不修改 UI 文件 |
| OpenCode 运行时配置 | 上游支持的 env/config | 仅使用上游支持的变量（`OPENCODE_PASSWORD`、XDG 目录、`TMPDIR`、`OPENCODE_DISABLE_AUTOUPDATE`、`OPENCODE_CONFIG_CONTENT` 等）；`OPENCODE_CONFIG_CONTENT` 现为 `{"update":"disable","experimental":{"session_asset":true}}`：前者禁用自更新，后者为上游 2.6.1 支持的实验性会话资产索引开关（2.0.3 起默认启用，会话媒体面板需要）；权限/模型配置由用户在应用内原生设置 |
| fnOS 适配层 | 本项目 | `gateway-proxy.mjs`、`cmd/*`、`manifest`、`wizard`、`i18n`、图标、打包/签名脚本 |
| 设置同步适配脚本 | 本项目（响应注入） | 网关在**返回给浏览器的 HTML 响应**中注入同源脚本；上游二进制/UI 文件在磁盘与包内保持原样 |

## 2. 当前基线与证据（v2.6.1 / FPK 2.0.3）

```json
{
  "upstream": "2.6.1",
  "release": "https://github.com/anomalyco/opencode/releases/tag/v2.6.1",
  "asset": "opencode-linux-x64-baseline.tar.gz",
  "archiveSize": 128270828,
  "archiveSha256": "90802c57ae6c1aab322744314812c9ca4c9aee5ea994d3f79d55d48036e5ea02",
  "binarySha256": "25c545e46011ddbed9db0bd66c6fd5da406548572e51c74e4b918ed1f02761e6",
  "binaryVersion": "opencode v2.6.1",
  "ui": {
    "mode": "upstream-bundled",
    "note": "Rune Web UI is embedded in the upstream binary and served by opencode serve; the gateway proxies it under /app/opencode-fnos/ using relative URLs. No local UI build is performed."
  }
}
```

- `archiveSha256` 来自官方 Release 的 `SHA256SUMS`；下载归档后已核对一致；
- 官方归档解包出的 `opencode` 二进制 SHA256 = `25c545e4…`，与 npm `@opencode/cli-linux-x64(-baseline)@2.6.1` 二进制一致；`opencode --version` = `opencode v2.6.1`；
- 仓库内**没有**任何 `.patch` / `.diff`，也没有上游源码副本（`packages/` 下只有本项目的 `opencode-gateway`）；
- 2.6.1 起上游已把 Web UI 改为 `packages/desktop` 的 Rune WAsm 应用并内置于二进制，旧的 `packages/app` 源码构建路径不再存在；本项目不构建/携带 `server/ui` 静态文件，`verify-fpk.sh` 会拒绝包含 `server/ui` 的包。

## 3. 必须遵守的发布检查清单

每次构建/签名前执行（`build-fpk.sh` / `sign.sh` 已自动调用）：

```bash
./scripts/dev-check.sh
./scripts/verify-upstream-integrity.sh
```

脚本检查：
1. 二进制存在且可执行，SHA256 与 `docs/upstream-baseline.json` 一致；
2. `opencode --version` 与基线版本一致；
3. `docs/upstream-baseline.json` 的 `archiveSha256` 有效、`ui.mode == "upstream-bundled"`；
4. `apps/opencode-fnos/app/server/BASELINE` 与基线 upstream 一致；
5. 仓库/应用目录内无 `server/ui` 静态 UI、无 `BUILD-INFO.json` 残留；
6. 仓库内无 `.patch`/`.diff`，`packages/` 下无上游源码副本；
7. `verify-fpk.sh`：包内成员、无 `server/ui`、`server/opencode` 实际 SHA256 与基线一致、`UPSTREAM-INFO.json` 与 baseline/manifest 一致、网关含设置同步与同源凭据 shim（`FNOS_UI_CREDENTIAL_SHIM`）且无 `OPENCODE_UI_DIR` 依赖。

## 4. 两个明确的“打包/适配例外”（需保持）

1. **运行时配置**：`OPENCODE_DISABLE_AUTOUPDATE=1` + `OPENCODE_CONFIG_CONTENT={"update":"disable","experimental":{"session_asset":true}}` 是上游支持的运行时配置；`update:"disable"` 防止包内二进制被自更新替换，`experimental.session_asset` 启用上游 2.6.1 默认关闭的会话资产索引（会话媒体面板需要，2.0.3 起）；不改代码/二进制/UI 文件。
2. **适配脚本注入**（设置同步 + 同源凭据 shim，2.0.1 起）：网关在代理上游 HTML 响应时插入同源 `<script src=".../__gateway/ui-settings-bootstrap.js">`，用于界面设置的自动恢复/保存；该脚本同时在页面启动前包装 `window.fetch`，仅对**同源**请求强制 `credentials: "same-origin"`（上游 2.6.1 Rune UI 默认 `omit`，fnOS 统一网关依赖会话 Cookie 注入 `X-Trim-*`；跨源请求不修改，不读取/不转发 Cookie 值）。**上游二进制、源码、内置 UI 文件在磁盘与包内均不修改**；注入仅存在于网关返回的响应中（2.6.1 上游 HTML 无显式 `<head>` 时插入在 `<html …>` 之后，仍先于 `boot.js` 执行）。

> 旧版（2.5.1）曾因静态 UI 子路径需要 `--base=/app/opencode-fnos/` 构建；2.6.1 起上游 UI 已内置且使用相对 URL，由网关统一前缀反代，**该例外已移除**。

除以上两项外，任何对上游源码/二进制/数据库/UI 文件的修改都视为违规，禁止合入。

## 5. 上游升级流程

1. 从官方 Release 取 `SHA256SUMS` 与 `opencode-linux-x64-baseline.tar.gz`（或从官方 npm 包核对二进制哈希；最终以官方归档为准）；
2. 更新 `docs/upstream-baseline.json`（upstream、archiveSha256、binarySha256、binaryVersion、ui 信息）与 `apps/opencode-fnos/app/server/BASELINE`；
3. 运行 `./scripts/build-fpk.sh`、`./scripts/verify-fpk.sh`；
4. 在浏览器中实测网关反代加载新 UI、设置同步（换 origin、清缓存、旧设置迁移）、WS/SSE、API；
5. 更新 `README.md`/`docs/STATUS.md`/`CHANGELOG.md`/上架材料并记录 [VALIDATION.md](VALIDATION.md)；
6. 重新签名并发布。
