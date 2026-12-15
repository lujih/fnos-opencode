# 上游一致性绝对守则（UPSTREAM-INTEGRITY）

> **绝对守则**：打包内容中的 OpenCode 必须与上游 <https://github.com/anomalyco/opencode> **完全一致**；
> **不修改 OpenCode 任何代码/二进制/数据库**；本项目仅把它打包为飞牛 fnOS 原生应用，并遵守飞牛开发文档规范。

## 1. 适用范围

| 层 | 归属 | 允许的适配 |
| --- | --- | --- |
| OpenCode CLI/Server 二进制 | 上游 Release | **原样使用**，校验官方 SHA256；不解包改二进制、不 strip、不打补丁 |
| OpenCode Web UI | 上游源码（同 tag） | 用**官方构建参数** `--base=/app/opencode-fnos/` 构建；不修改源码 |
| OpenCode 运行时配置 | 上游支持的 env/config | 仅使用上游支持的变量（如 `OPENCODE_PASSWORD`、XDG 目录、`TMPDIR`）；权限/模型配置由用户在应用内原生设置 |
| fnOS 适配层 | 本项目 | `gateway-proxy.mjs`、`cmd/*`、`manifest`、`wizard`、`i18n`、图标、打包/签名脚本 |

## 2. 当前基线与证据（v2.5.1 / FPK 1.0.20）

```json
{
  "upstream": "2.5.1",
  "release": "https://github.com/anomalyco/opencode/releases/tag/v2.5.1",
  "asset": "opencode-linux-x64-baseline.tar.gz",
  "archiveSha256": "44fb9fb3de611c98ea42a1f5b5fc016952044f69afafd392b86f867b64291def",
  "binarySha256": "68a16c6e3c1ee6d1872bfdc8d5f42aeedfed863cfff3fc4a69e895678d9e025b",
  "binaryVersion": "opencode v2.5.1",
  "uiBuild": {
    "source": "upstream tag v2.5.1 packages/app",
    "command": "VITE_OPENCODE_VERSION=2.5.1 bun run build --base=/app/opencode-fnos/",
    "sourceModified": false
  }
}
```

- `archiveSha256` 来自官方 Release 的 `SHA256SUMS`；`scripts/fetch-upstream.sh` 下载时执行 `sha256sum -c` 校验；
- `binarySha256` 为解包后的 `opencode` 二进制，已安装/已打包版本一致（`68a16c6e…`）；
- 仓库内**没有**任何 `.patch` / `.diff`，也没有上游源码副本（`packages/` 下只有本项目的 `opencode-gateway`）；
- 上游 UI `index.html` 在磁盘/包内保持原样（哈希与 `BUILD-INFO.json` 一致、无注入标记）；设置同步脚本只在网关响应中注入（例外 3）；
- 最新 FPK 1.0.20：二进制 SHA256 与基线一致；`server/UPSTREAM-INFO.json` 随包校验。

## 3. 必须遵守的发布检查清单

每次构建/签名前执行（`build-fpk.sh` / `sign.sh` 已自动调用）：

```bash
./scripts/dev-check.sh
./scripts/verify-upstream-integrity.sh
```

脚本检查：
1. `app/server/opencode` 的 SHA256 与 `docs/upstream-baseline.json` 一致；
2. `opencode --version` 与基线版本一致；
3. `app/server/ui/BUILD-INFO.json` 的 `basePath` 为 `/app/opencode-fnos/`、`upstream` 与基线一致；
4. `app/server/ui/index.html` 哈希与 `BUILD-INFO.json` 的 `uiIndexSha256` 一致，且磁盘文件不含注入标记；
5. 仓库内无 `.patch`/`.diff`，`packages/` 下无上游源码副本；
6. 二进制存在且可执行；`verify-fpk.sh` 进一步校验包内 UI 文件哈希与 `server/UPSTREAM-INFO.json`。

## 4. 三个明确的“打包/适配例外”（需保持）

1. **UI 子路径构建**：`--base=/app/opencode-fnos/` 是上游官方构建参数，不是改代码；不这样做无法通过 fnOS 统一网关在 `/app/opencode-fnos` 下托管 UI。
2. **禁用自更新**：`OPENCODE_DISABLE_AUTOUPDATE=1` + `OPENCODE_CONFIG_CONTENT={"update":"disable"}` 是上游支持的运行时配置，用于防止包内二进制被自更新替换；不改代码。
3. **设置同步适配脚本注入（v1.0.19 起）**：网关在返回的 HTML 响应中插入同源 `<script src=".../__gateway/ui-settings-bootstrap.js">`，用于界面设置的自动恢复/保存。**上游源码、二进制、`index.html`、`_assets` 文件在磁盘和包内均不修改**；`verify-upstream-integrity.sh` 校验磁盘 `index.html` 不含注入标记且哈希与 `BUILD-INFO.json` 一致，`verify-fpk.sh` 校验包内 UI 文件哈希。

除以上三项外，任何对上游源码/二进制/数据库/UI 文件的修改都视为违规，禁止合入。
