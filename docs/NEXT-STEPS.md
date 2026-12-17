# 当前待办与后续路线（v2.0.0 / OpenCode 2.6.1）

## 0. 立即（P0）

1. **确认目标浏览器兼容性**：OpenCode 2.6.1 的 Rune Web UI 需要 WebAssembly JSPI。
   - 要求 Chrome/Edge **137+**、Firefox **153+**、Safari **27+**（iPhone/iPad 需 **iOS 27+** 的浏览器）；
   - 请在用户实际使用的设备/浏览器（含手机浏览器）上确认能否打开新 UI；若使用旧版华为/手机内置浏览器可能只会看到上游的 "Update your browser" 提示页。若不满足，需要升级浏览器/改用支持的 PC 浏览器，或由用户评估是否接受该上游限制。
2. **签名**：维护者 Root 终端运行：
   ```bash
   bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
   ```
   生成 `sign-build/opencode-fnos-x86-v2.0.0-oc-2.6.1-signed.fpk`（`sign.sh` 会自动跑 `verify-fpk.sh`）；记录 SHA256。
3. **真机 fnOS 安装/升级 v2.0.0**（保留旧版数据）并完成下方验收；
4. **开发者中心上传 v2.0.0 签名包 → 解析 → 提交审核**（审核说明见 [STORE-SUBMISSION.md](STORE-SUBMISSION.md) §4.1/§4.2）。

## 1. 真机验收清单

- [ ] 使用支持 JSPI 的浏览器（Chrome/Edge 137+）从 fnOS 桌面入口打开应用：Rune UI 正常加载（不再显示旧静态界面/升级浏览器页）；
- [ ] 升级前已修改过界面设置（主题/字体/布局/模型选择等）：升级后首次打开自动迁移/恢复；旧 `settings.v3` 迁移为 2.6.x 键；
- [ ] 修改主题/布局等设置 → 换访问地址（LAN ↔ FN Connect 域名等）打开 → 自动恢复；清浏览器站点数据后重开 → 自动恢复；
- [ ] 确认窗口/标签页/侧栏/最近路由不跨地址迁移（预期：上游按 origin 哈希），向用户说明；
- [ ] 应用设置仅授权目录/说明；升级后会话/项目/工作区/端口保留；应用中心状态正常（无异常退出误报）；
- [ ] 终端/WS 正常工作（PTY 新建、输入输出）；会话/模型/Provider 配置正常；
- [ ] 中文/非 ASCII 文件名读取 200（不再 500）；
- [ ] 授权目录诊断 `readable=true`；`/vol1` 读取正常；
- [ ] 应用日志无 ERROR（`/vol1/@appdata/opencode-fnos/logs/gateway.log`）；`/__gateway/diagnostics` 的 `settingsSync` 有快照；
- [ ] 卸载保留/删除数据行为正常；无静态 UI 旧目录残留影响。

## 2. 开源仓库同步（维护者）

- [ ] 本机改动提交并推送到 `https://github.com/lujih/fnos-opencode`（需 GitHub 凭据；之前用于发布的 PAT 已删除/建议已吊销）；
- [ ] 当前 `dist/opencode-fnos-x86-v2.0.0-oc-2.6.1-unsigned.fpk` SHA256 `c8ac4a97…`；向 GitHub 推送 `main` 与 tag `v2.0.0` 后由 Release workflow 构建/发布（若配置签名 secrets 则自动出 signed 包）；
- [ ] 清理旧包（本地及 GitHub）：
  ```bash
  ./scripts/clean.sh
  ```
  当前脚本会保留 v2.0.0 的 unsigned 包（与签名包若已生成）；旧 v1.0.20 包从 `dist/`/`sign-build/` 清理（GitHub Release 上的 v1.0.20 保留作历史版本）；
- [ ] 更新 GitHub Release Notes（上游 2.6.1、新 Rune UI、设置迁移、浏览器 JSPI 要求、包体减小）；
- [ ] 更新仓库 Secrets（`FNPACK_DEVELOPER_KEY` / `FNPACK_DEVELOPER_CERT`）以便后续自动签名（可选）。

## 3. 商店材料

- [ ] 用 v2.0.0 签名包在支持 JSPI 的桌面 Chrome/Edge 真机重拍商店截图（新 Rune UI 首屏、会话、终端/文件、应用设置授权目录），旧 2.5.1 UI 截图不再适用；
- [ ] 商店/客服文案补充浏览器要求（Chrome/Edge 137+、Firefox 153+、Safari 27+；iPhone/iPad 需 iOS 27+）；
- [ ] 更新应用详情页版本说明与审核说明；提交审核；
- [ ] 通过后「待发布 → 发布上线」，上线后复核应用中心安装/升级路径。

## 4. 后续（按需）

- 观察 2.6.1 上游 UI 的稳定性/升级（2.6.2+）：每次更新需跑网关反代与设置同步回归（HTML 注入点、相对 URL、CSP、浏览器 JSPI 要求）；
- 若上游更改 HTML/键名：同步调整网关注入与同步范围，保持不改上游文件；
- 可选：为按 origin 哈希的窗口/标签状态做上层迁移（当前遵循上游按 origin 设计，不推荐强行跨源改写）；
- 可选：文档/诊断页增加“当前浏览器 JSPI 支持检测”提示（前端检测 `WebAssembly.Suspending`/`promising`，纯适配层提示，不修改上游 UI）；
- 关注 fnOS ACL 卸载残留问题（[BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）；
- 定期 `scripts/clean.sh` 保持仓库整洁。

## 5. 已知遗留/注意

- 2.0.0 仅本机 headless/模拟网关验证；未在真实 fnOS 应用中心安装与用户手机浏览器上验收；
- DSH/其他 fnOS 应用与本应用共用 `/vol1/@appcenter/.../app.sock` 命名模式：本地测试务必显式隔离 `GATEWAY_SOCKET`（见 DEVELOPMENT.md）；
- 本次 2.6.1 主要验证覆盖 UI 加载/设置同步/迁移；终端 PTY、模型会话仍需真机补测。
