# 开发与本地构建（Development）

## 1. 原则与边界

- **不改上游**：OpenCode 源码/二进制/数据库/UI 文件零修改；仅保留 [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md) 记录的三个打包/适配例外；
- 改动范围：`apps/opencode-fnos/`（manifest/cmd/config/wizard/i18n/app）、`packages/opencode-gateway/`、`scripts/`、`docs/`；
- 每次提交前跑 `./scripts/dev-check.sh`。

## 2. 环境

| 工具 | 版本 | 用途 |
| --- | --- | --- |
| Linux x86_64 | fnOS 或 Debian 系 | 构建/运行 |
| Node.js | 24+ | 网关、构建脚本 |
| Bun | 1.4.4 | 构建上游 Web UI |
| fnpack | 1.3.3 | 打包 FPK |
| bash / curl / tar / python3 / openssl | 系统自带 | 脚本与校验 |

fnpack 下载地址（参考）：`https://static2.fnnas.com/fnpack/fnpack-1.3.3-linux-amd64`；放到 `PATH` 后 `fnpack --help` 可用。

## 3. 从干净 clone 构建

```bash
# 1) 上游二进制（官方 Release，脚本校验 SHA256SUMS）
./scripts/fetch-upstream.sh 2.5.1 x64-baseline

# 2) 上游源码 tag 归档（用于构建 Web UI；不修改源码）
./scripts/fetch-upstream-source.sh 2.5.1
# 产物：.cache/upstream-src/opencode-2.5.1

# 3) 官方构建参数构建 UI：--base=/app/opencode-fnos/（注意保留尾斜杠）
./scripts/build-ui.sh 2.5.1
# 产物：apps/opencode-fnos/app/server/ui/

# 4) 静态检查 + 一致性门禁 + 打包
./scripts/dev-check.sh
./scripts/build-fpk.sh
# 产物：dist/opencode-fnos-x86-v1.0.20-oc-2.5.1-unsigned.fpk

# 5) 校验
./scripts/verify-fpk.sh dist/opencode-fnos-x86-v1.0.20-oc-2.5.1-unsigned.fpk
```

维护者本地若有 `sign-build/apps/` 缓存（签名输入），`build-fpk.sh` 在缺少 `app/server/opencode`/`ui` 时会自动从该处引导，无需重复下载/构建上游；缓存不入 git。

签名（需要 fnOS 开发者私钥，仅维护者）：

```bash
bash sign-build/sign.sh /path/to/developer.key
```

## 4. 脚本一览

| 脚本 | 作用 |
| --- | --- |
| `scripts/dev-check.sh` | shell/JSON/manifest/i18n 占位符/文档链接 静态检查 |
| `scripts/fetch-upstream.sh` | 下载上游 release 二进制并校验 `SHA256SUMS` |
| `scripts/fetch-upstream-source.sh` | 下载上游 tag 源码归档（UI 构建用） |
| `scripts/build-ui.sh` | 用官方 `--base` 构建 UI（可设 `NPM_REGISTRY`） |
| `scripts/write-build-info.sh` | 生成 `ui/BUILD-INFO.json`（哈希/版本/基址） |
| `scripts/build-fpk.sh` | 组装、一致性校验、`fnpack build --nosign`、`verify-fpk` |
| `scripts/verify-upstream-integrity.sh` | 校验二进制 SHA256、UI index 哈希、无注入/无 patch |
| `scripts/verify-fpk.sh` | 校验 FPK 成员、体积、`UPSTREAM-INFO`、UI 哈希、签名状态 |
| `scripts/clean.sh` | 清理旧包/临时文件；`--all` 移除仓库内重复构建产物 |

## 5. 本地联调（不安装到应用中心）

可在临时目录模拟 fnOS 生命周期（避免影响真实应用数据）：

- 用临时 `TRIM_PKGVAR`/`TRIM_PKGETC`/`TRIM_PKGTMP` 运行 `cmd/install_callback`、`cmd/main start/stop/status`；
- 直接启动网关（开发模式）：设置 `GATEWAY_DEBUG_TCP` + `GATEWAY_DEV_BYPASS_ADMIN=1`，`OPENCODE_UPSTREAM` 指向本地 `opencode serve`；
- 设置同步测试（v1.0.19+）：用浏览器/Playwright 在不同 origin（如 `127.0.0.1` 与 `localhost`）打开应用，修改设置，确认快照与恢复；空状态/排除键/跨站校验见 [VALIDATION.md](VALIDATION.md)；
- 注意：测试请使用临时目录与明确的测试进程 PID，不要影响正在运行的 DSH/其他应用。

## 6. 代码地图

```text
packages/opencode-gateway/gateway-proxy.mjs   # 单文件零依赖网关：UI/反代/WS/SSE/设置同步/守护
apps/opencode-fnos/cmd/                       # 9 个 fnOS 生命周期脚本
apps/opencode-fnos/wizard/ + i18n/            # 安装/配置/升级/卸载向导（仅说明 + 卸载数据选项）
apps/opencode-fnos/manifest, config/, app/ui/ # FPK 元数据与网关入口
scripts/                                      # 构建/校验/清理
docs/                                         # 架构/状态/安全/设置/验证/上架
```

## 7. 约定

- `cmd/*` 可执行；失败写 `TRIM_TEMP_LOGFILE` 并非 0 退出；`status` 运行=0/未运行=3；
- 端口自动管理（默认 4096，占用自动切换），安装/配置/升级/重装保留已有值；
- 权限/模型使用 OpenCode 原生能力；不注入自定义权限/凭据；
- 上游升级：更新 `docs/upstream-baseline.json`、`manifest` desc/changelog、`BASELINE`、README/STATUS/CHANGELOG，重新构建/签名并跑一整轮真机验证；
- 提交前 `git diff` 只包含允许范围；不提交构建产物与敏感信息。

## 8. 排查

| 现象 | 检查 |
| --- | --- |
| 应用启动失败 | `PKGVAR/logs/gateway.log`、应用中心事件、`TRIM_TEMP_LOGFILE` |
| 网关 403 | `X-Trim-Isadmin` 是否由 fnOS 网关注入；入口是否管理员 |
| 应用中心“异常退出” | `cmd/main status` 返回码、`gateway.pid`/`app.sock` |
| 中文文件名 500 | 是否 v1.0.15+；网关日志是否有 `ERR_UNESCAPED_CHARACTERS` |
| 设置丢失 | 看 `/__gateway/diagnostics` 的 `settingsSync`；是否换 origin/清站点数据；尝试备份页导出 |
| 读不到 `/vol1` | 授权目录/重启/diagnostics `authorizedDirectories.readable`（见 AUTHORIZED-DIRECTORIES.md） |
