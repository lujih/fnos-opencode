# 项目状态（v1.0.20，2026-12-15）

## 1. 当前版本与产物

| 项 | 值 |
| --- | --- |
| FPK 版本 | **1.0.20** |
| 上游基线 | OpenCode **2.5.1**（二进制 SHA256 `68a16c6e3c1ee6d1872bfdc8d5f42aeedfed863cfff3fc4a69e895678d9e025b`） |
| 平台 | x86（`os_min_version=1.2.1202`，依赖 `nodejs_v24`） |
| 最新 unsigned | `dist/opencode-fnos-x86-v1.0.20-oc-2.5.1-unsigned.fpk`（185,311,232 B，SHA256 `21f9820b8e66a00c33c3f640ee7870dcb818deafda90b6ae4c36317c76575e16`） |
| 最新 signed | `sign-build/opencode-fnos-x86-v1.0.20-oc-2.5.1-signed.fpk`（185,318,200 B，SHA256 `0a1ba3e419324c7dfb2ecc666e36749e94bfa1e1fb274bf75c61031227c86fe9`） |
| 签名状态 | 已用开发者证书签名（`META-INF/{checksums.json,signature.json,developer.crt}`），待上传开发者中心 |
| 已安装（本机） | 见应用中心；v1.0.20 之前为 1.0.17/1.0.19 测试版本 |

## 2. 本轮（v1.0.18–1.0.20）完成项

| 版本 | 内容 |
| --- | --- |
| 1.0.18 | 移除向导端口项（自动管理、升级/重装/保存均保留）；新增手动“设置导出/导入”页 |
| 1.0.19 | **界面设置自动同步**：网关响应注入适配脚本 + NAS 按用户快照；启动前恢复、运行中自动保存；排除 `server`/`workspace`/`draft`；服务端合并写入、空状态防误清；离线 dirty 优先 |
| 1.0.20 | 修复升级向导 `${upgrade.portAutoTip}` 占位符（补 `[upgrade]` 键）；`dev-check` 增加全部 wizard/manifest 占位符校验；构建/签名强制校验 |

此前版本累计：新图标、移除自定义受限/标准模式（回归 OpenCode 原生权限）、移除向导模型配置、应用中心“异常退出”误报修复（status 改进程/socket）、中文文件名 500 修复（转发路径 percent-encode）、本机 git/python 运行时自适应、适配层加固（健康检查/CSRF/日志轮转/环境脱敏/优雅关闭/60s 就绪/端口与进程组/上游审计元数据）。

## 3. 关键校验（当前）

- 上游一致性：二进制与官方 Release 一致；UI `index.html` 哈希与 `BUILD-INFO` 一致；磁盘/包内 UI 无注入标记（注入仅发生在响应）；`verify-upstream-integrity.sh`、`verify-fpk.sh` 通过；
- 设置同步：`127.0.0.1` → `localhost` 自动恢复；字号修改跨源保持；清空 localStorage 后重载恢复；排除键不入快照；服务端合并保留旧键；空状态不覆盖 NAS 快照；无 CSP/JS 报错；
- 适配层：health 无头 200 / about 无头 403；restart 跨站 403 / 同源 202；中文路径 200；子进程无 `TRIM_*` 敏感变量；6MB 日志启动轮转；
- i18n：全部 wizard/manifest 占位符在中英文可解析；
- 生命周期：安装/升级/配置/重装保留自定义端口（实测 4229）；`dev-check` 通过。

详见 [VALIDATION.md](VALIDATION.md)、[ADAPTER-REVIEW.md](ADAPTER-REVIEW.md)、[SETTINGS-PERSISTENCE.md](SETTINGS-PERSISTENCE.md)。

## 4. 已知限制 / 风险

- 设置同步：已打开的**不同地址**页面不会实时热更新（重新打开/刷新恢复）；多设备后写覆盖；`settings.v3` 中权限自动批准偏好也会同步（单管理员，已确认）；Provider Key/会话始终在服务端，不参与同步；
- 上游升级若改 `<head>` 或 localStorage 键名：注入自动降级（不注入、页面照常）；键同步按通配收集，迁移由上游处理；每次升级需跑冒烟测试；
- fnOS 卸载后可能残留旧目录 ACL（平台行为，见 [BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）；
- 授权目录为整目录授权；AI 读取内容会发送给用户配置的模型服务商；
- 仅 x86；依赖 `nodejs_v24`；不声明 git/python 强依赖（可选自适应）。

## 5. 待办

1. 开发者中心上传 v1.0.20 签名包 → 解析 → 更新审核（审核说明见 [STORE-SUBMISSION.md](STORE-SUBMISSION.md)）；
2. 真机验证：v1.0.19+ 设置自动同步（改主题/字号/模型选择 → 换网络/地址 → 打开确认自动恢复）；升级向导提示显示正常；
3. 真机截图更新（应用设置现在仅授权目录/说明，无端口/模型字段）；
4. 后续：跟上游里程碑升级；可选实现跨设备实时同步（当前仅打开/刷新时恢复）；持续清理旧包与临时文件（`scripts/clean.sh`）。

## 6. 历史

- 历史逐版本日志已清理，完整记录见 `git log`；
- 当前验证记录见 [VALIDATION.md](VALIDATION.md)；审查报告见 [ADAPTER-REVIEW.md](ADAPTER-REVIEW.md)。
