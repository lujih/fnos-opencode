# 当前待办与后续路线（v2.6.5 / OpenCode 2.6.5，x86 + ARM64）

> 详细修复计划（版本策略、批次、验收标准与测试）见 [REMEDIATION-PLAN-2.6.5.md](REMEDIATION-PLAN-2.6.5.md)。

## 0. 立即（P0）

1. ~~**签名 v2.6.5（x86 + arm）**~~ ✅ 已完成（维护者签发，本地 `sign-build/`，不入 git）：
   ```bash
   bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
   ```
   生成 `sign-build/opencode-fnos-x86-v2.6.5-oc-2.6.5-signed.fpk` 与 `sign-build/opencode-fnos-arm-v2.6.5-oc-2.6.5-signed.fpk`；脚本会分别 `verify-fpk.sh`。
2. ~~**x86 真机升级 2.6.5**~~ ✅ 已安装（2026-12-21 核对为 2.6.5 / OpenCode 2.6.5）；以下功能仍需复验：
   - 验证此前报错的 Web UI panic 不再出现；
   - **重点验证浏览器兼容**：上游 2.6.4 起最低要求降为 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI；用旧手机浏览器/华为浏览器重新尝试；
   - 验证同源反向代理会话过期后不再卡“Connect to a server”（2.6.4 修复）；Web 粘贴可用；
   - 设置跨地址同步（A 改 → 等 2–3 秒 → B 打开）、会话媒体面板（`session_asset`）、2.6.5 快捷键/侧栏/全宽预览；
   - 终端/会话/中文文件名/授权目录正常。
3. **ARM 真机验证**：安装 `opencode-fnos-arm-v2.6.5-oc-2.6.5-signed.fpk`，验证启动/UI/API/WS/终端/媒体/设置同步；x86 构建机只能做交叉校验。
4. **开发者中心提交**：上传 x86 与 arm 的 v2.6.5 签名包 → 解析 → 更新审核说明（[STORE-SUBMISSION.md](STORE-SUBMISSION.md)，479 字）；旧版本标注被 2.6.5 替代。

## 1. 真机验收清单（x86 2.6.5）

- [ ] Chrome/Edge 114+、Firefox 112+、Safari 17.4+（或 iOS 17.4+）从 fnOS 入口打开；旧浏览器提示可接受；
- [ ] 新 UI 加载正常（2.6.5 Home/设置/快捷键/侧栏/全宽预览以官方为准）；
- [ ] 长时间会话/子代理/Media 面板操作不再出现 “OpenCode ran into a problem / range … index out of range for slice”；
- [ ] 同源反向代理会话过期后（例如 FN Connect 会话失效/重登）能恢复到应用，而不是卡在连接服务器；
- [ ] 设置跨地址同步正常；旧 `settings.v3` 迁移正常；清站点数据后从 NAS 快照恢复；
- [ ] Media 面板可加载会话媒体；`GET /api/experimental/session/<id>/asset` 返回 200；
- [ ] Web 粘贴无需浏览器 clipboard-read 权限（视浏览器实现）；
- [ ] 终端/WS、模型对话、中文文件名、授权目录、应用中心状态正常；升级后数据/端口保留。

## 2. 真机验收清单（ARM64 2.6.5）

- [ ] `opencode-fnos-arm-v2.6.5-oc-2.6.5-signed.fpk` 在 ARM 设备可安装/升级（`platform=arm`）；
- [ ] 启动后上游版本为 v2.6.5（`/__gateway/about` 或包的 `UPSTREAM-INFO.json`）；
- [ ] UI/API/WS/终端/Media/设置同步按 x86 清单抽检；
- [ ] 记录 ARM 设备型号与 fnOS 版本，补入 [VALIDATION.md](VALIDATION.md)。

## 3. 开源仓库同步（维护者）

- [ ] 提交本机 2.6.5 改动并推送到 `https://github.com/lujih/fnos-opencode`（需 GitHub 凭据）；
- [ ] 创建 tag `v2.6.5` 触发 GitHub Release；workflow 已更新为 2.6.5、x86+arm 拉取/构建/签名/上传；Release Notes 标注旧版本 superseded；
- [ ] 检查 GitHub Secrets（`FNPACK_DEVELOPER_KEY`/`FNPACK_DEVELOPER_CERT`）；无 secrets 时只产出 unsigned（仅测试）；
- [ ] 清理本地旧包 `./scripts/clean.sh`；`.cache/` 归档可按需保留（不入 git）。

## 4. 商店材料

- [ ] 用 v2.6.5 签名包 + 受支持浏览器在真机重拍截图（新 Rune UI、会话、终端/文件、应用设置授权目录；勿暴露隐私）；
- [ ] 商店/客服文案：x86/ARM 设备安装匹配架构；2.6.5 浏览器最低要求 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（不再要求 JSPI）；同源反代/粘贴/崩溃修复说明；
- [ ] 应用详情页版本说明与审核说明更新；提交审核；发布上线后复核 x86 与 ARM 安装/升级与关键流程。

## 5. 后续（按需）

- 继续一包一版策略（2026-12-20 评估启动器方案后决定暂不实施）；应用版本号与上游同步（当前 2.6.5；`dev-check`/`verify-fpk` 强制校验）；每个上游同步版本更新 `docs/upstream-baseline.json`（分架构）、`.cache`/fetch、构建/签名/校验/上架；
- 关注上游 release notes：浏览器最低要求、Rune 崩溃修复、反向代理/同源凭据、`session_asset` 默认值/名称；
- 若后续再评估启动器方案，先确认飞牛应用中心对运行期下载/执行上游二进制的审核口径，并准备兼容清单 + 回滚设计（见讨论结论）；
- 可选：收集 2.6.5 新 localStorage 键并验证设置同步覆盖；维护者在真实旧版 Chrome/Firefox/Safari 上做兼容抽检；
- 关注 fnOS ACL 卸载残留（[BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）；
- 定期 `scripts/clean.sh`。

## 6. 已知遗留/注意

- 2.6.5 x86 本地验证已完成（模拟 fnOS 网关 + Chromium 160）；真机升级与真实多浏览器兼容仍待复验；
- 应用版本 = 上游版本（2.6.5）；开发者/发布者链接已更新为上游仓库/本仓库；2.2.0 过渡包被替代；
- 若仅适配层需修复而上游版本未变，三段式版本号无法复用 2.6.5，需另行确认修订版本方案（见 RELEASING）。
- ARM64 包仅完成交叉校验，未在 ARM 真机运行；
- 本地测试务必显式隔离 `GATEWAY_SOCKET`（见 DEVELOPMENT.md；避免影响 DSH 等应用）。
