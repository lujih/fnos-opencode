# 当前待办与后续路线（v2.0.3 / OpenCode 2.6.1）

## 0. 立即（P0）

1. **签名 v2.0.3**（Root 终端）：
   ```bash
   bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
   ```
   生成 `sign-build/opencode-fnos-x86-v2.0.3-oc-2.6.1-signed.fpk`；`sign.sh` 自动跑 `verify-fpk.sh`（校验 `FNOS_UI_CREDENTIAL_SHIM`、`x-fnos-adapter`、`session_asset`、二进制 SHA256、版本 2.0.3）。
2. **真机升级到 2.0.3**（应用中心手动安装签名包，保留数据）。
3. **验证会话媒体**：打开之前报错的会话（含 Media 面板）：
   - 面板应能加载会话媒体（不再提示 `session_asset`）；
   - 如希望时间线回复下直接展示图片/视频/音频，在应用内「设置 → 实验」中启用「时间线中的媒体」（客户端实验显示项；不开启则仅右侧 Media 面板可用）；
   - 若仍报错，管理员检查 gateway.log 与 `GET /api/experimental/session/<sessionID>/asset` 应返回 200（不应是 503）。
4. **确认设置跨地址同步仍正常**（2.0.2 已真机验证写入成功）：
   - 先在要保留设置的原地址打开 2–3 秒，再打开另一个地址；
   - 若旧版遗留 dirty 导致先打开者覆盖，重新在原地址改一次并等待即可。
5. **开发者中心上传 v2.0.3 签名包 → 解析 → 更新审核**（[STORE-SUBMISSION.md](STORE-SUBMISSION.md) §4.1/§4.2，443 字）；旧 2.0.0/2.0.1/2.0.2 用 2.0.3 替代。

## 1. 真机验收清单（2.0.3）

- [ ] 支持 Wasm JSPI 的浏览器（Chrome/Edge 137+、Firefox 153+、Safari 27+）从 fnOS 入口打开；
- [ ] 界面完整加载；旧版 2.0.2 的会话 Media 面板错误消失，会话媒体列表/预览正常（含图片/视频/音频/文档，视会话内容而定）；
- [ ] 设置跨地址同步仍正常（A 改偏好 → 等 2–3 秒 → B 打开自动恢复）；
- [ ] 旧 `settings.v3` 迁移正常；清站点数据后重开从 NAS 快照恢复；
- [ ] 应用设置仅授权目录/说明；授权目录/诊断正常；中文文件名正常；PTY/WS 终端正常；应用中心状态正常；
- [ ] 如浏览器不支持 JSPI：确认上游提示页并评估（需要升级浏览器/换设备）。

## 2. 排查

- 会话媒体报错：确认已安装 **2.0.3**；`grep "session_asset" /vol1/@appdata/opencode-fnos/logs/gateway.log` 无意义，直接看 `/api/experimental/session/<id>/asset` 状态码；上游子进程配置应为 `OPENCODE_CONFIG_CONTENT={"update":"disable","experimental":{"session_asset":true}}`；
- 设置未同步：检查 diagnostics 的 `settingsSync` 是否有键；gateway.log 搜 `ui settings saved`/`cross-origin ui-settings rejected`；浏览器 console 搜 `[fnos-ui-sync]`；
- 2.0.2 真机已确认 `ui settings saved` 出现（用户升级后 13:17–13:19 多次保存成功），若 2.0.3 后异常优先看浏览器/网关日志；
- 临时采样请求可启用 `GATEWAY_LOG_REQUESTS=1`（仅调试，定位后移除）。

## 3. 开源仓库同步（维护者）

- [ ] 提交本机 2.0.3 修复并推送到 `https://github.com/lujih/fnos-opencode`（需 GitHub 凭据）；
- [ ] 创建 tag `v2.0.3` 触发 GitHub Release；Release Notes 标注 2.0.0/2.0.1/2.0.2 superseded；如无签名 secrets 手动上传本地签名包；
- [ ] 确认仓库 Secrets（`FNPACK_DEVELOPER_KEY` / `FNPACK_DEVELOPER_CERT`）；
- [ ] 清理本地旧包 `./scripts/clean.sh`；旧 Release 保留为历史。

## 4. 商店材料

- [ ] 用 v2.0.3 签名包 + 支持 JSPI 的浏览器在真机重拍截图（Rune UI 首页、会话、终端/文件、应用设置授权目录；可含会话媒体面板，但勿暴露隐私内容）；
- [ ] 商店/客服文案：2.0.0/2.0.1/2.0.2 的问题请升级 2.0.3；会话媒体面板需 2.0.3；设置同步需 2.0.2+；浏览器要求（Chrome/Edge 137+、Firefox 153+、Safari 27+、iOS 27+）；
- [ ] 应用详情页版本说明与审核说明更新；提交审核；发布上线后复核安装/升级、设置同步、会话媒体。

## 5. 后续（按需）

- 关注上游 2.6.x 更新：回归网关反代、同源凭据 shim、设置跨地址同步、`session_asset` 等实验开关（上游可能改默认值/配置名）；
- 若上游默认启用 `session_asset` 或改为其他配置键，调整 `OPENCODE_CONFIG_CONTENT`；
- 可选：为实验功能提供应用设置开关（当前默认开启 `session_asset`，如不需要可反馈）；
- 可选：处理 Service Worker 预缓存请求不带 Cookie（模拟网关下 shell 预缓存 401，不影响主界面）；
- 关注 fnOS ACL 卸载残留（[BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）；
- 定期 `scripts/clean.sh`。

## 6. 已知遗留/注意

- 2.0.3 仅完成本地验证（会话资产 API 503→200、经网关 200）；真机会话媒体面板渲染待复验；
- 2.0.2 设置同步已真机验证（`ui settings saved`，8 键）；2.0.3 未回退设置同步逻辑；
- 窗口/标签页/侧栏状态不跨 origin 同步；
- 本地测试务必显式隔离 `GATEWAY_SOCKET`（见 DEVELOPMENT.md；避免影响 DSH 等应用）。
