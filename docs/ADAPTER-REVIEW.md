# 飞牛适配层审查与优化（v1.0.17）

> 范围：`gateway-proxy.mjs`、`cmd/*`、打包/签名脚本、manifest/wizard/i18n；**不涉及上游 OpenCode 代码/二进制**（见 `UPSTREAM-INTEGRITY.md`）。

## 1. 审查结论

| 维度 | 结论 |
| --- | --- |
| 上游一致性 | 二进制/版本与上游一致；UI 仅官方 `--base` 构建；无 patch/源码副本 |
| 入口与鉴权 | 统一网关 + 仅管理员；健康检查公开、管理接口需 `X-Trim-Isadmin` |
| 路径安全 | 解码校验 + 转发前按段 percent-encode；静态目录边界校验 |
| 子进程 | PATH/环境收敛；不继承 fnOS/wizard 敏感变量；PID/孤儿回收 |
| 生命周期 | start/stop/status 幂等；status 只依赖进程/socket；端口冲突自愈 |
| 日志 | 5MB 轮转（保留 1 份）；错误写入 `TRIM_TEMP_LOGFILE` |
| 发布门禁 | 构建/签名前校验二进制 SHA256、UI 基址、无 patch；包内写 `UPSTREAM-INFO.json` |

## 2. 本次修复/优化

| # | 项 | 修改 |
| --- | --- | --- |
| 1 | 健康检查 | `GET /__gateway/health` 不再要求管理员头（仅返回 gateway/upstream 状态），便于应用中心/监控探活；`about/diagnostics/restart` 仍需管理员 |
| 2 | 重启 CSRF | `POST /__gateway/restart` 校验 `Origin` 与 `Host` 同源；跨站请求 403 |
| 3 | 日志轮转 | 启动时 `gateway.log > 5MB` 轮转为 `.1`（只保留 1 份） |
| 4 | 子进程环境脱敏 | upstream 子进程删除 `TRIM_*`、`wizard_*` 环境变量，避免 API token/向导密钥泄露给 AI shell |
| 5 | 优雅关闭 | shutdown 调用 `server.closeAllConnections()`，避免 SSE/WS 长连接阻塞停止 |
| 6 | 诊断增强 | `/__gateway/diagnostics` 增加 upstream `attempts/lastError` |
| 7 | 启动就绪 | `cmd/main` 就绪等待 40s→**60s**（首次启动/DB 迁移） |
| 8 | 端口健壮性 | 校验端口为 1–65535；非法值回退 4096；占用自动切换 |
| 9 | 进程组停止 | stop 先读 PGID，仅当网关是组长时按组终止，否则只杀 PID（避免误伤） |
| 10 | 发布门禁 | `build-fpk.sh`/`sign.sh` 校验二进制 SHA256 与 `docs/upstream-baseline.json`；生成包内 `server/UPSTREAM-INFO.json`；`verify-fpk.sh` 校验元数据与 UI 基址 |

## 3. 验证记录

- 健康检查：无管理员头 `health=200`；`about=403`（管理接口仍受保护）；
- 重启：恶意 Origin `403`，同源 Origin `202`；
- 中文路径：`/api/fs/read/%E6%80%BB%E7%BA%B2.md` → `200` 且内容正确；
- 子进程环境：`TRIM_API_TOKEN`/`wizard_api_key` 未出现在 opencode 进程环境；
- 日志：6MB `gateway.log` 启动后轮转为 `gateway.log.1`；
- 上游一致性：包内二进制 SHA256 与上游基线一致（见 `UPSTREAM-INTEGRITY.md`）。

## 4. 保留的两个打包例外

1. UI 使用上游官方 `--base=/app/opencode-fnos/` 构建（不改源码）；
2. 禁用自更新（`OPENCODE_DISABLE_AUTOUPDATE=1` + `update:"disable"`，上游支持的运行时配置）。

除上述外，不得修改上游代码/二进制/数据库。


## 5. v1.0.19：界面设置自动同步（设置同步桥）

- 背景：OpenCode Web UI 的界面偏好只存浏览器 `localStorage`，按 origin 隔离；换网络/地址即回默认。
- 方案：网关在返回的 HTML 响应头部注入同源适配脚本（上游文件零修改），启动前从 NAS 快照恢复 `localStorage`，运行中自动回写；服务端按 `X-Trim-Userid` 存 `PKGVAR/settings/ui-<uid>.json`。
- 范围：`settings.v*` + 非敏感 `opencode.global.dat:*`；排除 `server`、`workspace.*`、`draft.*` 等；服务端合并写入，空本地状态不会抹掉 NAS 快照；离线 `dirty` 本地优先。
- 校验：上游磁盘 `index.html` 哈希与 `BUILD-INFO.json` 一致且无注入标记；包内 UI 文件哈希校验；二进制仍与上游一致。
- 测试：127.0.0.1 设置 → localhost 自动恢复；清空 localStorage 后重载恢复；字号修改跨 origin 保持；排除键不入快照；空状态防护；无 CSP/运行时报错。


## 6. v1.0.20：i18n 占位符防回归

- 现象：升级向导显示 `${upgrade.portAutoTip}` 字面量（`[upgrade]` 缺对应键）。
- 修复：补齐中英文 `upgrade.portAutoTip`；`dev-check.sh` 新增 wizard/manifest 全部 `${section.key}` 占位符校验；`build-fpk.sh` 与 `sign.sh` 强制执行 dev-check。
- 验证：包内 upgrade wizard + i18n 校验通过；`dev-check` 输出全部 OK。
