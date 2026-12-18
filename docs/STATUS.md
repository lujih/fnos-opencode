# 项目状态（v2.0.3 / OpenCode 2.6.1，2026-12-18）

## 1. 当前版本与产物

| 项 | 值 |
| --- | --- |
| FPK 版本 | **2.0.3**（修复会话媒体面板 `session_asset`；含 2.0.2 设置跨地址同步、2.0.1 同源凭据、2.0.0 的 OpenCode 2.6.1 同步） |
| 上游基线 | OpenCode **2.6.1**；二进制 SHA256 `25c545e46011ddbed9db0bd66c6fd5da406548572e51c74e4b918ed1f02761e6` |
| 官方归档 | `opencode-linux-x64-baseline.tar.gz`（128,270,828 B）；SHA256 `90802c57ae6c1aab322744314812c9ca4c9aee5ea994d3f79d55d48036e5ea02` |
| 平台 | x86（`os_min_version=1.2.1202`，依赖 `nodejs_v24`） |
| 最新 unsigned | `dist/opencode-fnos-x86-v2.0.3-oc-2.6.1-unsigned.fpk`（**130,538,891 B**，SHA256 `a69da886f3d163731878a2d27c61f56f9d3730b8204b1c8583eeb52af2950e1a`） |
| 最新 signed | 待维护者 Root 执行 `sign-build/sign.sh` 生成 `sign-build/opencode-fnos-x86-v2.0.3-oc-2.6.1-signed.fpk` |
| 包结构 | `server/opencode`（2.6.1，内置 Rune UI）+ `server/gateway-proxy.mjs` + `server/UPSTREAM-INFO.json`；**无 `server/ui`** |
| 已安装（本机） | 真机当前为 **2.0.2**（用户约 13:17 升级，设置同步已验证写入 NAS）；会话媒体面板报 `session_asset`；需升级 **2.0.3** |

## 2. 2.0.2 真机确认（设置跨地址同步已修复）

真机升级 2.0.2 后，gateway.log 出现多次：
```
[INFO] ui settings saved {"uid":"1000","keys":8,"incoming":8,"bytes":7695,"savedAt":...}
```
说明设置已成功写入 NAS 快照（`PKGVAR/settings/ui-1000.json`），2.0.2 的 Host 改写同源校验修复在真机生效；图一/图二设置可通过 NAS 快照同步。`NEXT-STEPS` 中“先原地址打开 2–3 秒再换地址”的首次迁移流程仍建议遵守（旧版遗留 dirty 状态）。
- 2.0.2 的修复细节见 §5 与 [VALIDATION.md](VALIDATION.md) §9。

## 3. 2.0.2 真机问题：会话媒体面板报 `session_asset`（2.0.3 修复）

**现象**：升级 2.0.2 后，会话右侧 Media 面板显示：
> Couldn't load session media. Check the connection and the server's session_asset setting.
> （中文：无法加载会话媒体，请检查连接和服务器的 session_asset 设置。）

**根因**：
- 上游 OpenCode 2.6.1 的媒体/会话资产接口（`GET /api/experimental/session/:id/asset` 等）受**实验性开关 `session_asset`** 控制，**正式版默认关闭**；关闭时接口返回 503：
  `{"_tag":"ServiceUnavailableError","message":"Session assets are off. Turn on the session_asset flag.","service":"session_asset"}`；
- 我们的网关启动 `opencode serve` 时只注入了 `OPENCODE_CONFIG_CONTENT={"update":"disable"}`，未启用该实验开关；面板/插件调用会话资产接口 → 503 → 报错；
- 不是网关路由、鉴权或浏览器问题（API 正常可达；UI/设置/会话均正常）。

**2.0.3 修复**：
- 网关默认配置改为 `OPENCODE_CONFIG_CONTENT={"update":"disable","experimental":{"session_asset":true}}`（上游支持的官方配置项；不改上游代码/二进制/UI 文件）；
- 上游 `session_asset` 启用后，`GET /api/experimental/session/:id/asset` 返回 200（本地默认 503 → 开启后 200；经网关同样 200）；Media 面板可正常读取会话资产列表；
- 如希望时间线回复下直接显示媒体，可在应用内「设置 → 实验」中开启「时间线中的媒体」（客户端实验显示项）。

**验证（本地）**：
- 直接上游：默认配置创建会话后 asset 接口 **503**；`OPENCODE_CONFIG_CONTENT` 加入 `experimental.session_asset:true` 后 **200**（`{"data":[],"cursor":{},"counts":null}`）；
- 经网关（2.0.3 gateway）：子进程环境包含上述配置，`POST /api/session` 后 `GET /api/experimental/session/<id>/asset` **200**；根页面 UI **200**；
- 尚未在真机 2.0.3 上实际打开有媒体的会话验证面板渲染（待升级复验）。

## 4. 历史修复摘要（保留）

- **2.0.2**：修复设置跨地址同步：fnOS 网关改写 Host（`Host $host` 去掉端口）导致旧同源校验误拒保存（403）；改用 `Sec-Fetch-Site`/`X-Fnos-Adapter`/Origin-Referer 校验；较新 NAS 快照覆盖旧 dirty；真机已验证保存成功；模拟双 origin 验证 A→B 自动恢复。
- **2.0.1**：注入脚本对**同源** fetch 强制携带会话凭据，修复 2.0.0 真机“无法连接到 OpenCode”（Rune UI 同源 API fetch 默认 `credentials: "omit"`，fnOS 网关未收到 Cookie → 不注入 `X-Trim-*`）。
- **2.0.0**：同步 OpenCode 2.6.1；Rune Web UI 内置于二进制、网关统一反代；无静态 UI（~124.5 MiB）；无尾斜杠 308；HTML 注入兼容无 `<head>`；设置同步适配 2.6.x（`opencode.global.dat:*`、`opencode-color-scheme`、旧裸 `settings.v3` 迁移；排除 server/历史/窗口/tabs.live/IndexedDB；合并写入、空状态防误清）。
- 2.0.3 起默认启用上游实验性的 `session_asset`（会话资产索引，本地索引图片/视频/音频/文档）。

## 5. 已验证 / 待验证

已验证：
- 官方归档 SHA256 与 `SHA256SUMS` 一致；二进制 SHA256 与 npm 2.6.1 包一致；
- `dev-check`、`verify-upstream-integrity`、`build-fpk`、`verify-fpk`（含 `FNOS_UI_CREDENTIAL_SHIM`、`x-fnos-adapter`、`session_asset`）通过；
- 真机 2.0.2：`ui settings saved`（UID 1000，8 键）多次出现 → 设置写 NAS 成功；
- 本地模拟 fnOS 网关（Cookie 门控 + Host 去端口 + 双 origin）验证 2.0.2 设置保存/恢复、dirty 冲突、跨站 403；
- 本地 2.0.3：上游会话资产接口 503 → 配置开启后 200；经网关 200；上游子进程环境含 `experimental.session_asset:true`；
- Chromium 160 经网关加载 2.6.1 Rune UI、PTY/WS、SSE、设置迁移等（2.0.0/2.0.1 阶段验证，代码未回退）。

待验证：
- 真机安装 2.0.3 后打开含媒体的会话，确认 Media 面板列出图片/视频/音频/文档（以及时间线媒体开关）；
- 真实 fnOS 浏览器 JSPI 兼容性；
- 2.0.3 签名与开发者中心上传/审核。

## 6. 已知限制 / 风险

- **浏览器要求（P0）**：2.6.1 Rune UI 需要 Wasm JSPI：Chrome/Edge 137+、Firefox 153+、Safari 27+（iPhone/iPad 需 iOS 27+）；
- **实验功能默认开启**：2.0.3 起默认启用上游 `experimental.session_asset`；属于上游实验开关，可能随上游版本变化；如不需要可反馈；
- 2.0.3 的媒体功能依赖上游 `session_asset` 资产索引；具体媒体文件若需额外实验开关（如 `media_blob`）可能另有行为，当前按上游提示仅启用 `session_asset`；
- 升级 2.0.2 后首次跨地址同步仍需“先原地址打开 2–3 秒再换地址”（旧 dirty 状态一次迁移）；
- 窗口/标签页/侧栏/最近路由（`opencode.window.*`、`tabs.live`）不跨 origin 同步；全局设置/主题/布局/模型/权限偏好会同步；
- IndexedDB 文档/草稿/预览不参与同步；
- 仅 x86；依赖 `nodejs_v24`；fnOS 卸载后可能残留旧目录 ACL（平台行为）。

## 7. 待办（按顺序）

1. Root 运行 `sign-build/sign.sh` 生成 **v2.0.3** 签名包（自动 `verify-fpk.sh`）；
2. 真机升级 **2.0.3**（保留数据）；打开有媒体的会话，验证 Media 面板/`session_asset` 不再报错；确认 2.0.2 的设置跨地址同步仍正常；
3. 开发者中心上传 v2.0.3 signed 包 → 解析 → 提交审核（[STORE-SUBMISSION.md](STORE-SUBMISSION.md)，443 字说明）；
4. 推送代码与 `v2.0.3` GitHub Release；旧 2.0.0/2.0.1/2.0.2 标注 superseded；
5. 上线后更新真机验证记录与 Release Notes。

> 历史：v1.0.20 及更早见 git 历史；2.0.0（同源凭据）→ 2.0.1（连接修复，设置保存被误拒）→ 2.0.2（设置同步修复）→ 2.0.3（会话媒体 `session_asset`）。
