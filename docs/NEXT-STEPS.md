# 当前待办与后续路线（v2.0.1 / OpenCode 2.6.1）

## 0. 立即（P0）

1. **签名 v2.0.1**（Root 终端）：
   ```bash
   bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
   ```
   生成 `sign-build/opencode-fnos-x86-v2.0.1-oc-2.6.1-signed.fpk`；`sign.sh` 自动跑 `verify-fpk.sh`（会校验 `FNOS_UI_CREDENTIAL_SHIM`、二进制 SHA256、版本 2.0.1）。
2. **真机升级到 2.0.1**（应用中心手动安装新签名包；保留数据），从 fnOS 桌面打开：
   - 2.0.0 的“无法连接到 OpenCode … 没有响应”应消失，界面正常进入；
   - 进行完整功能验证（见 §1）。
3. **开发者中心上传 v2.0.1 签名包 → 解析 → 更新审核**（审核说明见 [STORE-SUBMISSION.md](STORE-SUBMISSION.md) §4.1/§4.2）；如 2.0.0 已发布，确保被 2.0.1 取代。

## 1. 真机验收清单（2.0.1）

- [ ] 使用支持 Wasm JSPI 的浏览器（Chrome/Edge 137+、Firefox 153+、Safari 27+）从 fnOS 入口打开；
- [ ] 界面完整加载：会话/设置/终端/模型选择界面出现（不再“无法连接”/“Update your browser”）；
- [ ] API/WebSocket/PTY：新建终端、输入命令有输出；会话列表/设置可操作；
- [ ] 修改主题/布局等 → 换访问地址/清浏览器数据后自动恢复；旧 `settings.v3` 迁移成功；
- [ ] 中文文件名读取正常；授权目录/诊断/授权状态正常；应用设置仅授权目录/说明；
- [ ] 应用中心状态正常（无“异常退出”误报）；升级后会话/项目/工作区/端口保留；
- [ ] 如浏览器不支持 JSPI：确认上游提示页并评估（需要用户升级浏览器/换设备；非 2.0.1 可绕过）。

## 2. 开源仓库同步（维护者）

- [ ] 提交本机 2.0.1 修复并推送到 `https://github.com/lujih/fnos-opencode`（需 GitHub 凭据；之前用于发布的 PAT 已删除/建议吊销）；
- [ ] 创建 tag `v2.0.1` 触发 GitHub Release（工作流已移除 UI 构建；需签名 Secrets 才自动出 signed 包；否则手动上传本地签名包）；
- [ ] Release Notes 标注 v2.0.0 superseded（同源凭据问题）；清理本地旧包 `./scripts/clean.sh`；保留旧 Release 作历史；
- [ ] 确认仓库 Secrets（`FNPACK_DEVELOPER_KEY` / `FNPACK_DEVELOPER_CERT`）为最新。

## 3. 商店材料

- [ ] 用 v2.0.1 签名包 + 支持 JSPI 的浏览器在真机重拍商店截图（新 Rune UI 首页、会话、终端/文件、应用设置授权目录）；
- [ ] 商店/客服文案补充：2.0.0 连接问题请升级 2.0.1；浏览器要求（Chrome/Edge 137+、Firefox 153+、Safari 27+；iPhone/iPad 需 iOS 27+）；
- [ ] 应用详情页版本说明与审核说明更新；提交审核；
- [ ] 通过后「待发布 → 发布上线」，上线后复核安装/升级路径。

## 4. 后续（按需）

- 关注上游 2.6.x 更新：重点回归网关反代（HTML 注入点、相对 URL、CSP、WASM 资源压缩）与同源凭据 shim（若上游改为默认携带 Cookie，可评估移除 shim）；
- 如果真实 fnOS 安装 2.0.1 后仍偶发无法连接：先确认浏览器/网关请求是否携带 Cookie 与 `X-Trim-*`；可临时启用 `GATEWAY_LOG_REQUESTS=1` 获取请求路径/状态；再检查 fnOS 网关是否会改写/剥离 Cookie；
- 可选：文档/诊断页增加“当前浏览器 JSPI 支持检测”的适配层提示（不修改上游 UI）；
- 可选：处理 Service Worker 预缓存请求不带 Cookie 的情况（模拟网关下 shell 预缓存 401，不影响主界面；如需离线缓存可评估对 `sw.js` 响应的适配，但会增加对上游 SW 行为的干预，需谨慎）；
- 关注 fnOS ACL 卸载残留（[BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）；
- 定期 `scripts/clean.sh`。

## 5. 已知遗留/注意

- 2.0.1 仅完成本地模拟 fnOS 网关验证；真实 fnOS 安装与用户浏览器仍待复核；
- 窗口/标签页/侧栏状态不跨 origin 同步；
- 本地测试务必使用显式隔离 `GATEWAY_SOCKET`（见 DEVELOPMENT.md；避免影响 DSH 等应用）。
