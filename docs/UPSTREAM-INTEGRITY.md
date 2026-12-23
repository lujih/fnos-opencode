# 上游一致性绝对守则（UPSTREAM-INTEGRITY）

> **绝对守则**：打包内容中的 OpenCode 必须与上游 <https://github.com/anomalyco/opencode> **完全一致**；
> **不修改 OpenCode 任何代码/二进制/数据库/UI 文件**；本项目仅把它打包为飞牛 fnOS 原生应用，并遵守飞牛开发文档规范。

## 1. 适用范围

| 层 | 归属 | 允许的适配 |
| --- | --- | --- |
| OpenCode CLI/Server 二进制（x86 与 arm64） | 上游 Release | **原样使用**；按架构校验官方归档 SHA256 与二进制 SHA256、版本；不解包改二进制、不 strip、不打补丁；x86 与 ARM64 分别打包（`platform=x86` / `platform=arm`） |
| OpenCode Web UI（2.6.1 起 Rune/Wasm） | 上游二进制内置 | **由 `opencode serve` 原样提供**；网关按 `/app/opencode-fnos` 前缀反代；不构建/打包静态 UI、不修改 UI 文件 |
| OpenCode 运行时配置 | 上游支持的 env/config | 仅使用上游支持的变量（`OPENCODE_PASSWORD`、XDG 目录、`TMPDIR`、`OPENCODE_DISABLE_AUTOUPDATE`、`OPENCODE_CONFIG_CONTENT` 等）；权限/模型配置由用户在应用内原生设置。当前 `OPENCODE_CONFIG_CONTENT = {"update":"disable","experimental":{"session_asset":true}}`：禁用自更新 + 启用上游实验性会话资产索引（2.0.3 起，会话媒体面板需要） |
| fnOS 适配层 | 本项目 | `gateway-proxy.mjs`、`cmd/*`、`manifest`、`wizard`、`i18n`、图标、打包/签名/校验脚本 |
| 设置同步适配脚本 | 本项目（响应注入） | 网关在**返回给浏览器的 HTML 响应**中注入同源设置同步脚本（含 `X-Fnos-Adapter` 写请求头用于 fnOS Host 改写下的同源校验）；上游二进制/UI 文件在磁盘与包内保持原样 |

**自 2.6.3 起**：上游 Web UI 原生以同源凭据发送 API/SSE/WS 请求（上游 #72149），适配 fnOS 会话 Cookie 反向代理；2.0.1 临时注入的 `window.fetch` 凭据 shim 在 2.1.0 已移除（不再修改任何 fetch 行为）。

**自 2.6.4 起**：上游 Web UI 改用标准 async WebAssembly，浏览器最低要求降为 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI（[v2.6.4 notes](https://github.com/anomalyco/opencode/releases/tag/v2.6.4)）。

## 2. 当前基线与证据（OpenCode 2.6.7 / FPK 2.6.7-1；应用版本基于上游）

```json
{
  "upstream": "2.6.7",
  "release": "https://github.com/anomalyco/opencode/releases/tag/v2.6.7",
  "architectures": {
    "x86": {
      "platform": "x86",
      "asset": "opencode-linux-x64.tar.gz",
      "archiveSize": 129773307,
      "archiveSha256": "528ca8f31e1260ac12e3a1898227637fec5254fd0286f0b56dbe740b8ba87217",
      "binarySize": 271288496,
      "binarySha256": "e92f7128630d206bd32ae5a8e9adfed106b1c97082ffdc591e742ae6a396d34f",
      "binaryVersion": "opencode v2.6.7"
    },
    "arm": {
      "platform": "arm",
      "asset": "opencode-linux-arm64.tar.gz",
      "archiveSize": 127608651,
      "archiveSha256": "0dfa90d9c80b232d017b6d14432306e47ed491eb9e99efdf2a8c2b4e261ee184",
      "binarySize": 264752120,
      "binarySha256": "1eeba81d810fff55f6cfbbacbeb566ee8b39c542b21650137000879294643634",
      "binaryVersion": "opencode v2.6.7"
    }
  },
  "ui": {
    "mode": "upstream-bundled"
  }
}
```

- 两份归档的大小与 SHA256 均与官方 Release v2.6.7 的 GitHub 资产 digest 一致（x86 `528ca8f3…`、arm64 `0dfa90d9…`）；`.cache/` 中归档的 SHA256 也一致；
- 解包二进制 SHA256：x86 `e92f7128…`（`opencode v2.6.7`，271,288,496 B）；arm64 `1eeba81d…`（264,752,120 B，ELF AArch64；x86 主机上通过哈希 + ELF 校验，未执行）；
- 仓库内**没有**任何 `.patch` / `.diff`，也没有上游源码副本（`packages/` 下只有本项目的 `opencode-gateway`）；
- 上游 2.6.1 起 Web UI 改为 `packages/desktop` 的 Rune WAsm 应用并内置于二进制；本项目不构建/携带 `server/ui` 静态文件，`verify-fpk.sh` 会拒绝包含 `server/ui` 的包；`UPSTREAM-INFO.json` 为每个架构 staging 时生成（含 `arch`/`platform`/归档哈希/二进制哈希），仓库本身不跟踪它；
- 上游 2.6.4 起 Web UI 支持 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（标准 async WebAssembly，无需 JSPI）；2.6.7 为当前同步基线（包含 2.6.4 的同源反代会话过期修复、2.6.3 的原生同源凭据与 Rune 崩溃修复）；
- **发布方式与版本号（2026-12-20）**：评估启动器/运行期更新方案后，继续一包一版（每个上游同步版本一个 FPK）；应用/FPK 版本号与上游 OpenCode 版本同步（`manifest version = upstream`，`dev-check.sh`/`verify-fpk.sh` 强制）；开发者 `maintainer_url` 指向上游 `anomalyco/opencode`，发布者 `distributor_url` 指向本仓库 `lujih/fnos-opencode`；本文件基线仍要求 FPK 内二进制与官方版本一致。

## 3. 必须遵守的发布检查清单

每次构建/签名前自动执行：

```bash
./scripts/dev-check.sh
./scripts/verify-upstream-integrity.sh "" x86
./scripts/verify-upstream-integrity.sh "" arm
./scripts/build-fpk.sh --arch all
```

脚本检查：
1. 二进制存在且可执行；SHA256 与 `docs/upstream-baseline.json` 中对应架构一致；版本 x86 直接执行校验，arm 在非 aarch64 主机上校验 ELF AArch64 + 归档/二进制哈希；
2. `docs/upstream-baseline.json` 的 `architectures.{x86,arm}.archiveSha256` 有效、`ui.mode == "upstream-bundled"`；
3. `apps/opencode-fnos/app/server/BASELINE` 与基线 upstream 一致；
4. 仓库/应用目录内无 `server/ui` 静态 UI、无 `BUILD-INFO.json` 残留；
5. 仓库内无 `.patch`/`.diff`，`packages/` 下无上游源码副本；
6. `verify-fpk.sh`：包内成员、无 `server/ui`、`server/opencode` 实际 SHA256 与基线**对应架构**一致、manifest `version` 等于上游基线、`maintainer_url`/`distributor_url` 指向约定仓库、`platform` 与 `UPSTREAM-INFO.json` 的 `arch`/`platform`/归档哈希一致、`UPSTREAM-INFO.json` 与 baseline/manifest 一致、网关含设置同步注入与 `x-fnos-adapter`/`session_asset` 且无 `OPENCODE_UI_DIR` 依赖，并确认已移除旧凭据 shim（无 `nativeFetch`）；
7. `sign-build/sign.sh` 通过 `scripts/stage-app.sh` 分别为 x86 / arm 生成签名输入；签名前校验 key/cert 匹配；每个签名包再跑 `verify-fpk.sh`。

## 4. 两个明确的“打包/适配例外”（需保持）

1. **上游运行时配置**：`OPENCODE_DISABLE_AUTOUPDATE=1` + `OPENCODE_CONFIG_CONTENT={"update":"disable","experimental":{"session_asset":true}}` 均为上游支持的运行时配置；`update:"disable"` 防止包内二进制被自更新替换，`experimental.session_asset` 启用上游 2.6.x 默认关闭的会话资产索引（2.0.3 起；会话媒体面板需要）；不改代码/二进制/UI 文件。
2. **适配脚本注入**（设置同步 + 写入校验头）：网关在代理上游 HTML 响应时插入同源 `<script src=".../__gateway/ui-settings-bootstrap.js">`，用于界面设置的自动恢复/保存；保存请求携带 `X-Fnos-Adapter: ui-sync` 头，网关同源校验接受 `Sec-Fetch-Site: same-origin`、该适配器头、或 Origin/Referer 校验（fnOS 网关会改写 Host）。**上游二进制、源码、内置 UI 文件在磁盘与包内均不修改**；注入仅存在于网关返回的响应中（上游 2.6.x HTML 无显式 `<head>` 时插入在 `<html …>` 之后，先于 `boot.js` 执行）。

> 旧版（2.5.1）的 `--base` UI 构建例外、2.0.1–2.0.3 的凭据 fetch shim 均已移除：2.6.1+ 上游内置 Rune UI，2.6.3 上游原生发送同源凭据，2.6.4+ 使用标准 async WebAssembly、不再要求 JSPI。

## 5. 上游升级流程

1. 从官方 Release 取 `SHA256SUMS` 与各架构归档（`opencode-linux-x64.tar.gz`、`opencode-linux-arm64.tar.gz`），核对官方哈希；缓存到 `.cache/` 可离线校验（`fetch-upstream.sh` 会验证 `architectures.*`）；
2. 更新 `docs/upstream-baseline.json`（upstream、release、每个架构的 asset/archiveSize/archiveSha256/binarySize/binarySha256/binaryVersion、ui 信息）与 `apps/opencode-fnos/app/server/BASELINE`；
3. `./scripts/fetch-upstream.sh <version> all` → `./scripts/build-fpk.sh --arch all` → `./scripts/verify-fpk.sh` 两个包；
4. 在浏览器中实测网关反代加载新 UI、设置同步（换 origin、清缓存、旧设置迁移）、WS/SSE、API；检查上游 release notes 中与浏览器要求/反向代理/同源凭据/Rune 崩溃相关的变更（如已由上游原生支持，移除本项目多余 shim）；
5. 更新 `README.md`/`docs/STATUS.md`/`CHANGELOG.md`/上架材料并记录 [VALIDATION.md](VALIDATION.md)；
6. 重新签名（`sign-build/sign.sh` 默认签 x86+arm）并发布；ARM 包需在 ARM 真机复验。
