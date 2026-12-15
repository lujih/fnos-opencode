# 当前待办与后续路线（v1.0.20）

## 立即

0. **发布开源仓库**：在 GitHub 创建 `lujih/fnos-opencode`（或你的账号下仓库）→ `git remote add origin <url>` → 推送 `main`；配置仓库 Secrets（`FNPACK_DEVELOPER_KEY`、`FNPACK_DEVELOPER_CERT`）、开启 Discussions/Issues/Advisories、填写 Description/Topics；发布 `v1.0.20` tag 触发 GitHub Release（或手动上传签名包）；
1. **上传 v1.0.20 签名包**到开发者中心 → 等待解析（确认 1.0.20 / x86 / 签名）；
2. 解析通过后提交审核（审核说明见 [STORE-SUBMISSION.md](STORE-SUBMISSION.md) §4.1 或 §4.2）；
3. 如平台要求，用 v1.0.20 签名包补拍商店截图（应用设置现仅授权目录/说明）。

## 真机验收（v1.0.19+）

- [ ] 升级向导提示不再出现 `${upgrade.portAutoTip}`；
- [ ] 打开应用 → 改主题/字号/默认模型 → 关闭；
- [ ] 换网络/地址（如 LAN ↔ FN Connect）打开 → 设置自动恢复；
- [ ] 清除该站点浏览器数据后重开 → 设置自动恢复；
- [ ] 应用设置：仅授权目录与说明，无端口/模型字段；升级后端口/会话/工作区保留；
- [ ] 中文文件名文件可打开（不再 500）；
- [ ] 终端连接、敏感操作原生确认正常；
- [ ] `/__gateway/diagnostics` 中 `settingsSync.snapshot` 有记录；`/__gateway/health` 正常。

## 后续（按需）

- 观察设置同步在真实多设备/弱网下的表现；必要时增加“跨设备实时拉取”（当前为打开/刷新恢复）；
- 上游 OpenCode 里程碑升级（2.5.x → 2.6.x 按 major 处理）：更新基线、重新构建/签名、跑 [VALIDATION.md](VALIDATION.md) 冒烟；
- 反馈 fnOS 卸载后 ACL 残留问题（[BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）；
- 定期清理旧包/临时文件：`scripts/clean.sh`；
- 可选：应用内“设置同步状态/重置快照”入口（当前用诊断 + 手动删除快照文件）。
