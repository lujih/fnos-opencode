# 当前待办与后续路线（v2.6.7-2 / OpenCode 2.6.7，x86 + ARM64）

> 2.6.7 审查发现的问题与详细修复批次见 [REMEDIATION-PLAN-2.6.7.md](REMEDIATION-PLAN-2.6.7.md)（B0 立即止损 → B1 发布门禁 → B2 供应链 → B3 网关 → B4/B5 → B6 真机/商店）。

> **2.6.7-2 进展（2026-12-26）**：真机确认 2.6.7-1 设置跨地址同步失效（Referer 校验与上游 no-referrer 冲突），已在 `2.6.7-2` 修复并重建双架构 unsigned；**待 Root 签名与真机复验**。详见修复计划。

> **2.6.7**：纯上游同步；2.6.6-2 的网关 POST 同源判定修复保留。x86 真机上 2.6.6-2 已确认修复“终端无法打开”，2.6.7 待安装复验。

> 2.6.5 的详细修复计划见 [REMEDIATION-PLAN-2.6.5.md](REMEDIATION-PLAN-2.6.5.md)（历史）；2.6.6/2.6.7 为纯上游同步，适配层无功能改动。

## 0. 立即（P0）

1. **签名 2.6.7-2（x86 + arm）**：在 Root 终端运行 `bash sign-build/sign.sh`（上游仍为 OpenCode 2.6.7）。2.6.7-1 signed 因设置同步回归不再建议使用；按当前决定 Release 只提供 unsigned 测试包。
2. **x86 真机验收 2.6.7-2**：真机当前运行 2.6.7-1（2026-12-23 20:37 上线，包内哈希已核对）；待安装 2.6.7-2 后复验：
   - **设置跨地址同步**（2.6.7-1 失效，2.6.7-2 重点复验）；旧 `settings.v3` 迁移、清站点数据后从 NAS 快照恢复；
   - 用户已于 2026-12-26 在 2.6.7-1 真机确认：终端可打开并输入、会话消息可发送、媒体面板可加载、Service Worker 正常、授权目录可读写、中文文件名正常、应用中心与安装向导文案显示正常；
   - 终端/消息发送（2.6.6-2 的 403 修复）仍正常；此前 Web UI panic 不再出现；
   - **浏览器兼容**：Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（不再要求 JSPI）；旧手机浏览器/华为浏览器重试；
   - 同源反向代理/SSO 会话过期后不再卡“Connect to a server”；Web 粘贴可用；
   - 会话媒体面板（`session_asset`）、Service Worker、侧栏/设置与启动性能。
3. **ARM64**：无 ARM 真机，但按要求继续构建 arm 包（已交叉校验哈希/ELF/FPK）。**商店本轮只提交 x86**；ARM 包保留在本地/Release 测试资产，待 ARM 设备验证后再提交。
4. **开发者中心提交**：2.6.7-2 签名并完成真机复验后，上传 x86 签名包 → 解析 → 更新审核说明（[STORE-SUBMISSION.md](STORE-SUBMISSION.md)）；旧版本标注被 2.6.7-2 替代。**2.6.7-1 因设置同步回归不可提交**；arm 包待真机验证。

## 1. 真机验收清单（x86 2.6.7-2）

- [ ] Chrome/Edge 114+、Firefox 112+、Safari 17.4+（或 iOS 17.4+）从 fnOS 入口打开；旧浏览器提示可接受；
- [ ] 新 UI 加载正常（2.6.7 Home/设置/侧栏/媒体面板以官方为准）；
- [x] 终端可打开、可输入；会话消息可发送（POST 不再 403）——2026-12-26 用户确认（2.6.7-1）
- [ ] 长时间会话/子代理/Media 面板操作不再出现 “OpenCode ran into a problem / range … index out of range for slice”；
- [ ] 同源反向代理会话过期后（例如 FN Connect 会话失效/重登）能恢复到应用，而不是卡在连接服务器；
- [ ] 设置跨地址同步正常；旧 `settings.v3` 迁移正常；清站点数据后从 NAS 快照恢复（**2.6.7-1 失效，待 2.6.7-2 复验**）；
- [x] Media 面板可加载会话媒体——2026-12-26 用户确认（2.6.7-1）
- [ ] Web 粘贴无需浏览器 clipboard-read 权限（视浏览器实现）；
- [x] Service Worker 可安装并控制页面（真实 fnOS 前置网关下不得 403）——2026-12-26 用户确认（2.6.7-1）
- [x] 中文文件名、授权目录、应用中心与向导文案正常——2026-12-26 用户确认（2.6.7-1）；模型对话与升级后端口保留仍待逐项确认。

## 2. 真机验收清单（ARM64 2.6.7-2，无设备时仅构建校验）

- [ ] `opencode-fnos-arm-v2.6.7-2-oc-2.6.7-signed.fpk` 在 ARM 设备可安装/升级（`platform=arm`）；**当前无 ARM 设备，未完成，不得提交商店**；
- [ ] 启动后上游版本为 v2.6.7（`/__gateway/about` 或包的 `UPSTREAM-INFO.json`）；
- [ ] UI/API/WS/终端/Media/设置同步按 x86 清单抽检；
- [ ] 记录 ARM 设备型号与 fnOS 版本，补入 [VALIDATION.md](VALIDATION.md)。

## 3. 开源仓库同步（维护者）

- [ ] 提交本机 2.6.7 改动并推送到 `https://github.com/lujih/fnos-opencode`（需 GitHub 凭据；当前 github.com 不可达/无凭据，已阻塞）；
- [ ] 创建 tag `v2.6.7` 触发 GitHub Release；workflow 已按 baseline 动态拉取/构建，x86+arm 均会处理；Release Notes 标注旧版本 superseded；
- [ ] 检查 GitHub Secrets（`FNPACK_DEVELOPER_KEY`/`FNPACK_DEVELOPER_CERT`）；无 secrets 时只产出 unsigned（仅测试）；
- [ ] 清理本地旧包 `./scripts/clean.sh`（signed 默认受保护；归档旧 signed 用 `--prune-signed`）；`.cache/` 归档可按需保留（不入 git）。

## 4. 商店材料

- [ ] 用 v2.6.7 签名包 + 受支持浏览器在真机重拍截图（新 Rune UI、会话、终端/文件、应用设置授权目录；勿暴露隐私）；
- [ ] 商店/客服文案：x86/ARM 设备安装匹配架构；2.6.7 浏览器最低要求 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（不再要求 JSPI）；同源反代/粘贴/崩溃修复说明；
- [ ] 应用详情页版本说明与审核说明更新；提交审核；发布上线后复核 x86 与 ARM 安装/升级与关键流程。

## 5. 后续（按需）

- 继续一包一版策略（2026-12-20 评估启动器方案后决定暂不实施）；应用版本基线段与上游同步（当前 2.6.7；`dev-check`/`verify-fpk` 强制校验）；每个上游同步版本更新 `docs/upstream-baseline.json`（分架构）、`.cache`/fetch、构建/签名/校验/上架；
- 关注上游 release notes：浏览器最低要求、Rune 崩溃修复、反向代理/同源凭据、`session_asset` 默认值/名称；
- 若后续再评估启动器方案，先确认飞牛应用中心对运行期下载/执行上游二进制的审核口径，并准备兼容清单 + 回滚设计（见讨论结论）；
- 可选：收集 2.6.7 新 localStorage 键并验证设置同步覆盖；维护者在真实旧版 Chrome/Firefox/Safari 上做兼容抽检；
- 待排查：终端粘贴（聊天框 Ctrl+V 可用、右键不可用；终端两者均不可用），需终端页 paste/keydown 事件探针结果；
- 关注 fnOS ACL 卸载残留（[BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）；
- 定期 `scripts/clean.sh`。

## 6. 已知遗留/注意

- 2.6.7 x86 本地验证已完成（隔离网关 + Chromium 1255 CDP 双 origin）；真机升级与真实多浏览器兼容仍待复验；
- 应用版本 = 上游版本（2.6.7）；开发者/发布者链接指向上游仓库/本仓库；2.6.6-2 为上一版适配修复；
- 若仅适配层需修复而上游版本未变，使用 `2.6.7-1` 等后缀（见 RELEASING）。
- ARM64 包仅完成交叉校验，未在 ARM 真机运行；
- 本地测试务必显式隔离 `GATEWAY_SOCKET`（见 DEVELOPMENT.md；避免影响 DSH 等应用）。
