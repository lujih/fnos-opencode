# Fncode for OpenCode 用户手册（v2.6.5-1 / OpenCode 2.6.5）

## 1. 安装

- 应用中心 → 搜索/手动安装 `Fncode for OpenCode`（或由维护者提供签名包后在应用中心手动安装；GitHub Release 当前可能只有 unsigned 测试包）；
- 首次启动会自动创建私有工作区与本地服务，入口仅管理员可见；
- 先确认已安装 fnOS 的 `nodejs_v24` 运行时；安装包需与设备架构匹配（x86 → `opencode-fnos-x86-*`，ARM64 → `opencode-fnos-arm-*`）。

## 2. 浏览器要求（重要）

OpenCode 2.6.4 起，界面（上游内置 **Rune Web UI**）改用标准 **async WebAssembly**，**不再要求 WebAssembly JSPI**，浏览器要求明显降低。请使用以下或更新版本：

| 浏览器 | 最低版本 |
| --- | --- |
| Chrome / Edge | **114+** |
| Firefox | **112+** |
| Safari（macOS） | **17.4+** |
| iPhone / iPad 上的浏览器 | iOS **17.4+** 对应的 Safari/浏览器 |

> 低于上述版本的浏览器可能仍会显示上游的“不支持的浏览器”提示页，无法进入应用；升级浏览器即可。当前应用版本 2.6.5 与上游 OpenCode 2.6.5 同步；此前 2.6.1/2.6.3 曾要求较新的 JSPI 浏览器，现已不再需要。

## 3. 打开与访问

- 桌面/应用中心点击应用 → 在 fnOS 桌面窗口（统一网关 `/app/opencode-fnos`）打开；
- 仅管理员账号可用；普通用户看不到入口；
- 服务只监听 NAS 本机（`127.0.0.1`），不开放公网端口；
- 若直接访问不带尾斜杠的 `/app/opencode-fnos`，网关会自动 308 重定向到 `/app/opencode-fnos/`（保证内置 UI 的相对资源路径正确）。

## 4. 模型配置（在应用内完成）

1. 打开应用 → OpenCode 2.6.5 界面 → 设置（Settings → Providers/Auth 等）；
2. 选择/添加模型服务商（Anthropic、OpenAI、DeepSeek、OpenAI 兼容等），填写 API Key/baseURL（如需要）；
3. 选择默认模型后即可新建会话（新界面中为 "New session"/"Choose model" 等）。

> 本应用**不在 fnOS 向导/应用设置中收集模型配置**；模型凭据由 OpenCode 原生能力保存（应用数据目录内，0600），与上游行为一致。
> 应用免费，不含模型服务；模型费用由你的服务商收取。

## 5. 文件与工作区

- 默认私有工作区：仅应用可见（`/vol1/@appdata/opencode-fnos/workspace`），默认项目为 `workspace/default-project`（已 git init）；
- **应用默认读不到 `/vol1` 任何文件**，必须授权：
  1. 系统设置/应用中心 → 本应用 → 应用设置 → **可访问文件/授权目录** → 添加 `/vol1` 下具体目录（如 `/vol1/1000/projects`，不要选 `/vol1` 根）；
  2. 保存 → **停止并重新启动应用**；
  3. 使用方式：
     - 「打开项目 / Open project」对话框中直接输入完整路径（如 `/vol1/1000/docker`）；
     - 工作区 `PROJECT-PATHS.md` 列出可打开路径，可直接复制；
  4. 管理员可在浏览器打开 `.../app/opencode-fnos/__gateway/diagnostics` 查看授权目录与可读状态。

## 6. 权限与安全（OpenCode 原生模型）

- 权限完全由 OpenCode 原生 allow/ask/deny 模型决定，应用不注入自定义权限规则；
- 敏感操作（执行命令、联网抓取等）由 OpenCode 在界面中请求确认，请逐次确认；
- 文件访问仍受 fnOS 授权目录与系统 ACL 约束；
- 应用本身非 root、仅监听本机、经统一网关访问。

## 7. 设置持久化与换网络

- **服务端设置**（Provider/API Key、会话、项目、工作区）保存在 NAS 上，换网络/重启/升级都保留；
- **界面设置**（主题、布局、语言、模型选择/收藏、权限偏好等）自 v1.0.19 起自动同步到 NAS，**v2.0.2+ 适配 OpenCode 2.6.x 的新 Rune 存储（2.6.5 继续使用）**：换网络/地址、清浏览器站点数据、换设备后，打开应用会自动恢复；改动自动保存；
- **2.5.1 → 2.6.x 升级**：旧版裸 `settings.v3` 与 `opencode.global.dat:*` 会自动恢复，并由上游迁移到 2.6.x 新键；同步桥随后捕获新键；一般无需手动操作；
- **不参与同步**：`opencode.global.dat:server`、`prompt-history.v1`、`home.servers`、`rune.launch.*` 等敏感/历史项；`opencode.settings:*`（窗口/引导/迁移标记）、`opencode.window.*`（按服务器 origin 哈希隔离的标签页/侧栏/路由状态）、`tabs.live`、IndexedDB 草稿/预览；
  - 因此**标签页/侧栏/最近路由不跨地址迁移**（上游按 origin 哈希设计）；主题/布局/模型/权限偏好等全局设置会迁移；
  - **多地址设置同步**：2.0.2 修复了 fnOS 网关改写 Host 导致的保存被误拒；升级后先在你改设置的那个地址打开并等待 2–3 秒，再打开另一个地址；
- 仍建议固定使用一个访问地址；手动备份/迁移页保留：`.../app/opencode-fnos/__gateway/settings-backup`；
- 管理员可在 `.../__gateway/diagnostics` 的 `settingsSync` 查看快照；
- 详见 [SETTINGS-PERSISTENCE.md](SETTINGS-PERSISTENCE.md)。

## 8. 本机运行时优先级（自适应）

- 若你安装了 **Git** 应用：优先使用 `/var/apps/git/target/bin/git`（版本通常比系统新），否则回退系统 `git`；
- 若你安装了 **Python 3.14** 应用：优先使用 `/var/apps/python314/target/bin/python3`，否则回退系统 Python；
- 该行为**不声明强依赖**：未安装这些应用时自动使用系统命令，不影响应用启动；
- 注意：安装了 Python 3.14 应用后，AI/终端里的 `python3` 会指向 3.14；如需系统 Python 3.11，请使用绝对路径 `/usr/bin/python3`。

## 9. 安全与隐私

- AI 会在你授权的目录内读写，并可能把相关内容发送给你配置的模型服务商；
- 请只授权必要目录，不要在授权目录放置明文密钥；
- 本地数据位置与卸载保留策略见 [PRIVACY.md](PRIVACY.md)；
- 应用无第一方遥测、无公网端口、自更新已禁用；未配置公网远程访问/隧道；
- 上游 UI（Rune）由上游二进制原样提供；本应用仅反代并在响应中注入设置同步脚本；不改上游二进制/UI 文件。

## 10. 升级/卸载

- **升级**：应用中心更新（x86/ARM 各装匹配包），保留会话/配置/工作区/端口；2.6.1 起不再包含旧静态 UI，首次打开由上游 UI 接管并迁移旧界面设置；
- **卸载**：可选择保留数据（重装恢复）或删除会话/凭据/工作区（不会删除你的授权目录）；
- 已知平台行为：卸载后 fnOS 可能未清理旧目录 ACL，重装后旧目录仍可能可访问；如遇此情况请重新授权后再撤销，或联系飞牛支持。

## 11. FAQ

**Q：应用显示「OpenCode ran into a problem」并出现 `range end index … out of range for slice of length …`？**
A：这是上游 Rune Web UI 的运行时崩溃（与上游 #72121 的 `range start index …` panic 同类，多发生在绘制/子代理/复杂会话场景），**不是你的数据或网络问题**。OpenCode **2.6.3** 已更新 Rune 运行时修复该问题（#72160），并加入启动 Wasm 预热保护（#72165）；**2.1.0 起已修复，2.6.5 继续保留**，升级后重开即可。若极少数情况仍出现，点 **Reload**；仍复现可清理该站点缓存/存储后重开（设置会从 NAS 自动恢复），并把现象反馈给维护者。

**Q：会话媒体面板提示「无法加载会话媒体，请检查连接和服务器的 session_asset 设置」？**
A：这是 **2.0.2 及更早** 的问题：上游 OpenCode 2.6.1 的会话资产索引（`experimental.session_asset`）默认关闭，媒体面板请求会话资产时服务器返回 503。**2.0.3 起已在启动 OpenCode 时默认启用该上游实验开关**，2.1.0/2.6.5 继续保留，升级后即可加载；若仍为空，确认该会话确实包含图片/视频/音频/文档。若希望时间线内直接显示媒体，可在应用内「设置 → 实验」中打开「时间线中的媒体」。

**Q：打开应用显示「无法连接到 OpenCode http://…/app/opencode-fnos 没有响应。重试」？**
A：这是 **2.0.0** 的已知问题（上游 2.6.1 Rune UI 的同源 API 请求默认 `credentials: "omit"`，fnOS 网关未收到会话 Cookie）。**2.0.1 起已修复**（适配脚本仅对同源请求强制携带同源凭据）；请升级到最新 **2.6.5**，升级后点「重试」/刷新即可（OpenCode 2.6.3 起上游原生发送同源凭据）。

**Q：在一个网址改的设置（如「自动接受权限」「显示智能体」），换另一个网址打开没有同步？**
A：这是 **2.0.1** 的已知问题：fnOS 统一网关会改写 Host（端口被去掉），导致旧的同源校验把设置保存误判为跨站请求（403），设置只留在浏览器本地。**升级到 2.0.2 起已修复**（真机 2.0.2 已验证设置保存成功）；升级后请先在你要保留设置的那个地址打开应用并等待 2–3 秒（让设置写入 NAS 快照），再打开另一个地址；之后两个地址会自动同步。

**Q：打开应用只显示 “Update your browser to use OpenCode” / 空白？**
A：这是上游浏览器要求。OpenCode 2.6.4+ 已改用标准 async WebAssembly 并取消 JSPI 要求；最低 **Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iPhone/iPad 需 iOS 17.4+）**。升级到 **2.6.5** 后，此前因 JSPI 限制打不开的旧浏览器可重新尝试；仍低于最低版本时请升级浏览器/换设备。

**Q：升级 2.6.5 后浏览器要求有变化吗？**
A：有，变宽松了。OpenCode 2.6.4 起不再要求 WebAssembly JSPI；Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+ 即可。当前应用版本 2.6.5 对应 OpenCode 2.6.5，并保留之前的 Rune 崩溃修复、设置同步与媒体修复。

**Q：打开项目时看不到 /vol1？**
A：`/vol1` 根目录不可浏览；请直接输入完整路径（可从工作区 `PROJECT-PATHS.md` 复制）。

**Q：授权目录显示可读但 AI 不读？**
A：检查 OpenCode 界面中的权限确认提示（shell/联网等操作需要你在界面确认）；确认在会话中打开的是该目录项目。

**Q：升级到 2.6.5 后原来的标签页/主题还在吗？**
A：主题/布局/语言/模型选择等全局设置会自动恢复并由上游完成 2.5.1→2.6.x 迁移；标签页/侧栏/最近路由按服务器 origin 哈希存储，属上游行为，不跨地址迁移。详见 [SETTINGS-PERSISTENCE.md](SETTINGS-PERSISTENCE.md)。

**Q：没有 API Key 能做什么？**
A：可以打开界面、配置设置、授权目录、查看诊断；AI 对话需要模型 Key。
