# 当前待办与后续路线（v2.0.2 / OpenCode 2.6.1）

## 0. 立即（P0）

1. **签名 v2.0.2**（Root 终端）：
   ```bash
   bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
   ```
   生成 `sign-build/opencode-fnos-x86-v2.0.2-oc-2.6.1-signed.fpk`；`sign.sh` 自动跑 `verify-fpk.sh`（校验 `FNOS_UI_CREDENTIAL_SHIM`、`x-fnos-adapter`、二进制 SHA256、版本 2.0.2）。
2. **真机升级到 2.0.2**（应用中心手动安装签名包，保留数据）。
3. **按原地址优先顺序验证设置同步**：
   - 先打开你**改过设置的那个地址**（截图为 IPv6 直连地址 `http://[2409:...]:5666/app/opencode-fnos`），进入「偏好设置」，确认「自动接受权限」「显示智能体」仍是你设置的状态；
   - 保持该页面打开 **2–3 秒**（让适配脚本把设置写入 NAS 快照；可等待日志出现 `ui settings saved`）；
   - 再打开另一个地址（`https://csxzzorx.fnos.net/...`），确认两项设置与前者一致；
   - 若第二个地址先打开导致其旧本地设置写入快照：回到第一个地址重新设置一次，等待 2–3 秒，再刷新第二个地址即可（2.0.2 会用较新快照覆盖旧 dirty）。
4. **开发者中心上传 v2.0.2 签名包 → 解析 → 更新审核**（审核说明 [STORE-SUBMISSION.md](STORE-SUBMISSION.md) §4.1/§4.2）；如 2.0.0/2.0.1 已上传/发布，用 2.0.2 替代并标注旧版问题。

## 1. 真机验收清单（2.0.2）

- [ ] 支持 Wasm JSPI 的浏览器（Chrome/Edge 137+、Firefox 153+、Safari 27+）从 fnOS 入口打开；
- [ ] 界面完整加载（会话/设置/终端/模型选择）；
- [ ] 两个访问地址（IPv6 HTTP 与 FN Connect HTTPS，或局域网 IP/域名）之间：在 A 改偏好设置 → 等 2–3 秒 → B 打开自动恢复；反向 B→A 也通过；
- [ ] 旧 `settings.v3` 迁移正常；清浏览器站点数据后重开可从 NAS 快照恢复；
- [ ] 同地址刷新/重启应用后设置保留；升级后会话/项目/工作区/端口保留；
- [ ] 应用设置仅授权目录/说明；授权目录/诊断正常；中文文件名正常；PTY/WS 终端正常；应用中心状态正常；
- [ ] 如浏览器不支持 JSPI：确认上游提示页并评估（需要用户升级浏览器/换设备；非本应用可绕过）。

## 2. 排查（若设置仍不同步）

- 管理员打开 `.../__gateway/diagnostics`，查看 `settingsSync` 是否有键（无键=从未成功保存）；
- gateway.log（`/vol1/@appdata/opencode-fnos/logs/gateway.log`）搜索：
  - `ui settings saved`：保存成功；
  - `cross-origin ui-settings rejected`：2.0.2 起会带 origin/host/site/adapter；若出现，把该行（脱敏）发给维护者；
  - `[fnos-ui-sync] settings save failed` 在浏览器 console（F12）中确认客户端错误；
- 两个地址必须是同一 fnOS 用户（同一 UID）；确认两个地址都能看到同一授权目录/工作区；
- 设置同步只覆盖 `opencode.global.dat:*` 等全局 UI 偏好；窗口/标签页/侧栏/最近路由不参与同步（上游按 origin 哈希）；
- 临时采样：启动参数可加 `GATEWAY_LOG_REQUESTS=1`（通过应用设置/启动脚本修改需重新安装；仅调试用），可看到每次请求路径/状态；定位完请移除。

## 3. 开源仓库同步（维护者）

- [ ] 提交本机 2.0.2 修复并推送到 `https://github.com/lujih/fnos-opencode`（需 GitHub 凭据；之前 PAT 已删除/建议吊销）；
- [ ] 创建 tag `v2.0.2` 触发 GitHub Release；Release Notes 标注 2.0.0/2.0.1 superseded；如无签名 secrets，手动上传本地签名包；
- [ ] 确认仓库 Secrets（`FNPACK_DEVELOPER_KEY` / `FNPACK_DEVELOPER_CERT`）；
- [ ] 清理本地旧包 `./scripts/clean.sh`；旧 Release 作为历史保留。

## 4. 商店材料

- [ ] 用 v2.0.2 签名包 + 支持 JSPI 的浏览器在真机重拍截图（新 Rune UI 首页、会话、终端/文件、应用设置授权目录；**偏好设置页可用于展示**，但勿暴露隐私）；
- [ ] 商店/客服文案：2.0.0 连接问题与 2.0.1 设置不同步问题请升级 2.0.2；升级后先在要保留设置的地址打开 2–3 秒；浏览器要求（Chrome/Edge 137+、Firefox 153+、Safari 27+、iOS 27+）；
- [ ] 应用详情页版本说明与审核说明更新；提交审核；发布上线后复核安装/升级与设置同步。

## 5. 后续（按需）

- 关注上游 2.6.x 更新：回归网关反代（HTML 注入点、相对 URL、CSP、WASM 资源压缩）、同源凭据 shim、设置跨地址同步与同源校验；
- 若上游改为默认携带 Cookie，可评估移除 shim；若上游更改 `settings.v3`/`rune.settings` 键名，更新同步白名单与验证；
- 可选：设置页/诊断页展示“当前同步状态”（避免用户猜测）；
- 可选：处理 Service Worker 预缓存请求不带 Cookie（模拟网关下 shell 预缓存 401，不影响主界面）；
- 关注 fnOS ACL 卸载残留（[BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）；
- 定期 `scripts/clean.sh`。

## 6. 已知遗留/注意

- 2.0.2 仅完成本地模拟 fnOS 网关验证（Cookie 门控 + Host 去端口 + 双 origin + Chromium 160）；真实 fnOS 安装与用户手机浏览器仍待复核；
- 窗口/标签页/侧栏状态不跨 origin 同步；
- 本地测试务必显式隔离 `GATEWAY_SOCKET`（见 DEVELOPMENT.md；避免影响 DSH 等应用）。
