# 当前待办与后续路线（v2.1.0 / OpenCode 2.6.3，x86 + ARM64）

## 0. 立即（P0）

1. **签名 v2.1.0（x86 + arm）**：
   ```bash
   bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
   ```
   生成 `sign-build/opencode-fnos-x86-v2.1.0-oc-2.6.3-signed.fpk` 与 `sign-build/opencode-fnos-arm-v2.1.0-oc-2.6.3-signed.fpk`；`sign.sh` 会分别跑 `verify-fpk.sh`（校验 platform、对应架构二进制哈希、`x-fnos-adapter`/`session_asset`、无旧 shim）。
2. **x86 真机升级 2.1.0**（应用中心手动安装 x86 signed 包，保留数据）：
   - 此前的 “OpenCode ran into a problem / range … index … out of range for slice…” 应不再出现（上游 2.6.3 Rune 运行时修复 + 启动预热保护）；
   - 验证 Home 界面、会话/终端、设置跨地址同步（A 改 → 等 2–3 秒 → B 打开）、Media 面板（`session_asset` 仍启用）、中文文件名、授权目录；
   - 如仍出现 panic：记录浏览器 console 报错/截图与操作步骤，反馈维护者；可先 Reload / 清理该站点存储后重开。
3. **ARM 真机验证**：在 ARM fnOS 设备安装 `opencode-fnos-arm-v2.1.0-oc-2.6.3-signed.fpk`，验证启动、UI、API/WS、终端、会话媒体、设置同步；x86 构建机只能做交叉校验（哈希/ELF/FPK）。
4. **开发者中心提交**：上传 x86 与 arm 两个 v2.1.0 签名包 → 解析（确认版本 2.1.0、platform、签名）→ 更新审核说明（[STORE-SUBMISSION.md](STORE-SUBMISSION.md)，486 字）；旧 2.0.0/2.0.1/2.0.2/2.0.3 标注被 2.1.0 替代。

## 1. 真机验收清单（x86 2.1.0）

- [ ] 支持 Wasm JSPI 的浏览器（Chrome/Edge 137+、Firefox 153+、Safari 27+）从 fnOS 入口打开；
- [ ] 新 UI 加载正常（2.6.3 Home/设置入口以官方为准）；
- [ ] 长时间会话/子代理/Media 面板操作后无 “OpenCode ran into a problem / range … index out of range for slice” 崩溃；
- [ ] 设置跨访问地址同步仍正常；旧 `settings.v3` 迁移正常；清站点数据后从 NAS 快照恢复；
- [ ] Media 面板可加载会话媒体；`GET /api/experimental/session/<id>/asset` 返回 200；
- [ ] 终端/WS、模型对话、中文文件名、授权目录、应用中心状态正常；
- [ ] 升级后会话/项目/工作区/端口保留，应用设置仅授权目录/说明。

## 2. 真机验收清单（ARM64 2.1.0）

- [ ] `opencode-fnos-arm-v2.1.0-oc-2.6.3-signed.fpk` 在 ARM 设备应用中心可安装/升级（`platform=arm`）；
- [ ] 启动后 `opencode --version` 为 v2.6.3（或通过 `/__gateway/about` 的 upstreamVersion 确认）；进程正常；
- [ ] UI/API/WS/终端/Media/设置同步按 x86 清单抽检；
- [ ] 记录 ARM 设备型号与 fnOS 版本，补入 [VALIDATION.md](VALIDATION.md)。

## 3. 开源仓库同步（维护者）

- [ ] 提交本机 2.1.0 改动并推送到 `https://github.com/lujih/fnos-opencode`（需 GitHub 凭据）；
- [ ] 创建 tag `v2.1.0` 触发 GitHub Release；workflow 已改为 x86+arm 拉取/构建/签名/上传；Release Notes 标注 2.0.0–2.0.3 superseded；
- [ ] 检查 GitHub Secrets（`FNPACK_DEVELOPER_KEY`/`FNPACK_DEVELOPER_CERT`）；无 secrets 时只产出 unsigned 包（仅测试）；
- [ ] 清理本地旧包 `./scripts/clean.sh`；上游缓存 `.cache/` 可按需保留（不入 git）。

## 4. 商店材料

- [ ] x86 用 v2.1.0 签名包在支持 JSPI 的真机重拍截图（新 Rune UI、会话、终端/文件、应用设置授权目录；媒体面板可作截图但勿暴露隐私）；
- [ ] ARM 如需商店截图/说明，用 ARM 真机 + arm 包拍摄/验证；
- [ ] 商店/客服文案：x86/ARM 设备安装匹配架构；2.0.x 问题升级 2.1.0；2.6.3 崩溃修复说明；浏览器要求（Chrome/Edge 137+、Firefox 153+、Safari 27+、iOS 27+）；
- [ ] 应用详情页版本说明与审核说明更新；提交审核；发布上线后复核 x86 与 ARM 安装/升级与关键流程。

## 5. 后续（按需）

- 关注上游 2.6.x/2.7.x release notes：反向代理认证、Rune 运行时崩溃修复、session_asset 开关默认值/名称变化；
- 升级上游时更新 `docs/upstream-baseline.json`（分架构）、`.cache`/fetch、构建/签名/校验两个架构；若上游继续原生化（如默认开启 session_asset），可移除本项目相应配置项；
- 增加 CI 交叉校验 ARM 包（哈希/ELF）与自动测试（当前 release workflow 已构建/签名/校验两个架构）；
- 可选：ARM 真机验证记录、更多真实浏览器（Huawei/HarmonyOS、Firefox、Safari）验证；
- 关注 fnOS ACL 卸载残留（[BUGREPORT-FNOS-ACL.md](BUGREPORT-FNOS-ACL.md)）；
- 定期 `scripts/clean.sh`。

## 6. 已知遗留/注意

- 2.1.0 x86 已在本地模拟 fnOS 网关 + Chromium 160 验证 UI/设置同步/媒体 API；真实真机长时间稳定性待升级后确认；
- ARM64 包仅完成交叉校验（哈希、ELF AArch64、FPK 校验），**未在 ARM 真机运行**；
- 用户截图中的 panic 具体触发条件无法在本机复现；修复依据上游 2.6.3（#72160/#72121 同类、#72165）；
- 本地测试务必显式隔离 `GATEWAY_SOCKET`（见 DEVELOPMENT.md；避免影响 DSH 等应用）。
