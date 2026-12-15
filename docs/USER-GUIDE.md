# Fncode for OpenCode 用户手册（v1.0.20）

## 1. 安装

- 应用中心 → 搜索/手动安装 `Fncode for OpenCode`（或内测包）；
- 首次启动会自动创建私有工作区与本地服务，入口仅管理员可见。

## 2. 打开与访问

- 桌面/应用中心点击应用 → 在 fnOS 桌面窗口（统一网关 `/app/opencode-fnos`）打开；
- 仅管理员账号可用；普通用户看不到入口；
- 服务只监听 NAS 本机，不开放公网端口。

## 3. 模型配置（在应用内完成）

1. 打开应用 → OpenCode 界面 → 设置（Providers/Auth）；
2. 选择/添加模型服务商（Anthropic、OpenAI、DeepSeek、OpenAI 兼容等），填写 API Key/baseURL（如需要）；
3. 选择默认模型后即可新建会话。

> 本应用**不在 fnOS 向导/应用设置中收集模型配置**；模型凭据由 OpenCode 原生能力保存（应用数据目录内，0600），与上游行为一致。
> 应用免费，不含模型服务；模型费用由你的服务商收取。

## 4. 文件与工作区

- 默认私有工作区：仅应用可见（`/vol1/@appdata/opencode-fnos/workspace`），默认项目为 `workspace/default-project`（已 git init）；
- **应用默认读不到 `/vol1` 任何文件**，必须授权：
  1. 系统设置/应用中心 → 本应用 → 应用设置 → **可访问文件** → 添加 `/vol1` 下具体目录（如 `/vol1/1000/projects`，不要选 `/vol1` 根）；
  2. 保存 → **停止并重新启动应用**；
  3. 使用方式：
     - 「打开项目」对话框中直接输入完整路径（如 `/vol1/1000/docker`）；
     - 工作区 `PROJECT-PATHS.md` 列出可打开路径，可直接复制；
  4. 管理员可在浏览器打开 `.../app/opencode-fnos/__gateway/diagnostics` 查看授权目录与可读状态。

## 5. 权限与安全（OpenCode 原生模型）

- 权限完全由 OpenCode 原生 allow/ask/deny 模型决定，应用不注入自定义权限规则；
- 敏感操作（执行命令、联网抓取等）由 OpenCode 在界面中请求确认，请逐次确认；
- 文件访问仍受 fnOS 授权目录与系统 ACL 约束；
- 应用本身非 root、仅监听本机、经统一网关访问。

## 6. 设置持久化与换网络

- **服务端设置**（Provider/API Key、会话、项目、工作区）保存在 NAS 上，换网络/重启/升级都保留；
- **界面设置**（主题、布局、语言、模型选择/收藏、权限偏好等）从 v1.0.19 起**自动同步到 NAS**：换网络/地址、清浏览器站点数据、换设备后，打开应用会自动恢复；改动自动保存；
- 不同步敏感/大项：`opencode.global.dat:server`、`opencode.workspace.*`、`opencode.draft.*`；Provider Key 本来就在服务端；
- 仍建议固定使用一个访问地址；手动备份/迁移页保留：`.../app/opencode-fnos/__gateway/settings-backup`；
- 管理员可在 `.../__gateway/diagnostics` 的 `settingsSync` 查看快照信息；
- 详见 `docs/SETTINGS-PERSISTENCE.md`。

## 7. 本机运行时优先级（自适应）

- 若你安装了 **Git** 应用：优先使用 `/var/apps/git/target/bin/git`（版本通常比系统新），否则回退系统 `git`；
- 若你安装了 **Python 3.14** 应用：优先使用 `/var/apps/python314/target/bin/python3`，否则回退系统 Python；
- 该行为**不声明强依赖**：未安装这些应用时自动使用系统命令，不影响应用启动；
- 注意：安装了 Python 3.14 应用后，AI/终端里的 `python3` 会指向 3.14；如需系统 Python 3.11，请使用绝对路径 `/usr/bin/python3`。
- 运行时选择会写入安装/升级日志；可用 `which git`、`python3 --version` 查看当前解析结果。

## 8. 安全与隐私

- AI 会在你授权的目录内读写，并可能把相关内容发送给你配置的模型服务商；
- 请只授权必要目录，不要在授权目录放置明文密钥；
- 本地数据位置与卸载保留策略见应用内 `docs/PRIVACY.md`；
- 应用无第一方遥测、无公网端口、自更新已禁用；未配置公网远程访问/隧道。

## 9. 升级/卸载

- 升级：应用中心更新，保留会话/配置/工作区/设置快照/本机端口；
- 卸载：可选择保留数据（重装恢复）或删除会话/凭据/工作区（不会删除你的授权目录）；
- 已知平台行为：卸载后 fnOS 可能未清理旧目录 ACL，重装后旧目录仍可能可访问；如遇此情况请重新授权后再撤销，或联系飞牛支持。

## 10. FAQ

**Q：打开项目时看不到 /vol1？**
A：`/vol1` 根目录不可浏览；请直接输入完整路径（可从工作区 `PROJECT-PATHS.md` 复制）。

**Q：授权目录显示可读但 AI 不读？**
A：检查 OpenCode 界面中的权限确认提示（shell/联网等操作需要你在界面确认）；确认在会话中打开的是该目录项目。

**Q：没有 API Key 能做什么？**
A：可以打开界面、配置设置、授权目录、查看诊断；AI 对话需要模型 Key。
