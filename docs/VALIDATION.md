# 验证记录（v1.0.20 当前）

> 环境：fnOS 1.2.1202 x86 真机；Node 24（`nodejs_v24`）；OpenCode 2.5.1；本地联调使用临时 PKGVAR 与上游 `opencode serve`。旧版逐次记录已归档为 git 历史，本文件只保留当前有效证据。

## 1. 静态与发布门禁

| 项 | 结果 |
| --- | --- |
| `scripts/dev-check.sh` | shell 语法、JSON、manifest、i18n 占位符全部 OK |
| `scripts/verify-upstream-integrity.sh` | 二进制 SHA256 与 `docs/upstream-baseline.json` 一致；UI index 哈希与 BUILD-INFO 一致；磁盘 index 无注入标记；无 patch/上游源码副本 |
| `scripts/verify-fpk.sh`（v1.0.20） | 成员/体积/`UPSTREAM-INFO.json`/UI index 哈希/无注入标记/签名状态通过 |
| 签名包（v1.0.20） | `META-INF/{checksums.json,signature.json,developer.crt}` 存在；manifest 1.0.20 / x86 |

## 2. 上游一致性

- 官方 Release 资产 `opencode-linux-x64-baseline.tar.gz`（archive SHA256 `44fb9fb3…`）；解包二进制 SHA256 `68a16c6e…`；`opencode --version` = v2.5.1；
- 二进制/已安装/包内一致；仓库仅 `packages/opencode-gateway`（无上游源码副本）；无 `.patch`/`.diff`；
- UI 由上游 tag v2.5.1 官方 `--base=/app/opencode-fnos/` 构建；磁盘 `index.html` 哈希与 `BUILD-INFO.json` 一致，设置同步脚本仅在网关响应注入。

## 3. 设置同步（v1.0.19，CDP 自动测试）

| 场景 | 结果 |
| --- | --- |
| 在 `127.0.0.1:8112` 修改设置（字号 14→18） | 约 1–2s 内上传；服务端快照含 `settings.v3`，排除 `server` |
| 换 `http://localhost:8112` 打开 | `window.__FNOS_UI_SYNC__.applied=true`；字号 18 恢复；Provider 相关键不参与 |
| 清空 localStorage 后重载 | NAS 快照未被清空；重载自动恢复字号 18 |
| 排除键 `opencode.global.dat:server`、workspace | 未进入快照 |
| 仅提交部分键 | 服务端合并，保留旧键 |
| 无管理员头访问页面/引导脚本 | 403；管理员 200 |
| 跨站 Origin 写设置 | 403 |
| CSP / 浏览器运行时报错 | 0 |

> 说明：`settings.v3` 中的权限偏好（含自动批准）按用户确认纳入同步；Provider API Key、会话、项目不参与。

## 4. 适配层加固（v1.0.17，本地联调）

- `/__gateway/health` 无管理员头 = 200；`about` = 403；`restart` 恶意 Origin = 403、同源 = 202；
- 中文路径读取 `/api/fs/read/%E6%80%BB%E7%BA%B2.md` = 200 且内容正确；
- 上游子进程环境无 `TRIM_API_TOKEN`/`wizard_*`；
- 6MB `gateway.log` 启动后轮转为 `gateway.log.1`；
- 网关 5MB 轮转、优雅关闭、诊断 `attempts/lastError` 已生效。

## 5. 生命周期与端口（v1.0.18）

- 全新安装 → `UPSTREAM_PORT=4096`；
- 改为 4229 后：`upgrade_callback`（带旧 `wizard_port=4096`）、`config_callback`、`install_callback` 均保留 4229；`main start` 实际监听 127.0.0.1:4229；
- 端口占用自动切换并持久化（历史验证）。

## 6. 升级向导 i18n（v1.0.20）

- 包内 `wizard/upgrade` 引用的 `${upgrade.portAutoTip}` 在中英文 `i18n` 均存在；
- `dev-check` 扫描全部 wizard/manifest 占位符通过；`build-fpk`/`sign.sh` 强制该检查。

## 7. 待真机确认（v1.0.20 上传后）

- 升级向导提示、商店升级包安装；
- 换网络/地址、清缓存后的自动恢复（真实 fnOS 浏览器/桌面环境）；
- 应用设置仅授权目录/说明；终端、中文文件、模型原生配置。
