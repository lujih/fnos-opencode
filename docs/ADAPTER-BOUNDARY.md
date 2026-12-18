# 适配边界：只做 fnOS 侧适配，不改上游

> **绝对守则**：OpenCode 与上游 <https://github.com/anomalyco/opencode> 完全一致，不改任何代码/二进制/DB/UI 文件。
> 校验方式与证据见 [`docs/UPSTREAM-INTEGRITY.md`](UPSTREAM-INTEGRITY.md) 与 `scripts/verify-upstream-integrity.sh`。

## 原则

**不改 opencode 上游代码/二进制/数据库/UI**。所有改动限定在 FPK 应用骨架与适配层：

| 允许（fnOS 侧） | 不允许（上游） |
| --- | --- |
| `manifest` / `config/resource` / `config/privilege` | 修改 opencode 源码（`packages/**`） |
| `wizard/*`、`i18n/*` | patch/重编译上游二进制（除上游自己支持的构建参数） |
| `cmd/*` 生命周期脚本 | 修改 opencode DB 表/行（预注册项目、改会话等） |
| `app/ui/config`（入口/网关配置） | fork/改写上游 Web UI 代码 |
| `packages/opencode-gateway/gateway-proxy.mjs`（独立适配层：UI/API 反代 + 设置同步桥） | 修改上游默认配置语义 |
| 文档、打包/签名/校验脚本 | 拦截/篡改上游 API 语义 |
| 设置同步 + 写入校验头：网关响应注入适配脚本 + NAS 快照（例外 2） | 修改上游源码/UI 文件/二进制/数据库 |
| 通过网关按前缀反代上游内置 Web UI（2.6.1+） | 修改/重新打包上游 UI 资源 |
| 按架构 staging 打包 x86/arm（2.1.0+） | 修改上游二进制/标注错误架构 |

## 上游支持的扩展点（我们只使用这些）

- 环境变量：`OPENCODE_PASSWORD`、`OPENCODE_CONFIG_CONTENT`、`OPENCODE_DISABLE_AUTOUPDATE`、XDG 目录、`TMPDIR` 等；
- 配置注入：`OPENCODE_CONFIG_CONTENT` 为 `{"update":"disable","experimental":{"session_asset":true}}`（上游支持的配置项：禁用自更新；2.0.3 起启用实验性会话资产索引，供会话媒体面板；2.1.0 保留；权限/模型一律用应用内原生配置）；
- 启动参数：`opencode serve --hostname --port`；2.6.1 起其内置 Rune Web UI 由上游自己在 `/` 提供；
- 反向代理其 UI/HTTP/WS/SSE：网关适配层（按 `/app/opencode-fnos` 前缀反代；无尾斜杠挂载 308 重定向）；
- 实验性会话资产索引（`session_asset`，2.0.3）：通过上游支持配置启用，媒体列表/内容仍由上游原生 API 提供；
- 设置同步桥 + 写入校验头（例外 2）：上游源码/二进制/内置 UI 文件不改，仅网关在代理 HTML 响应中注入同源脚本：按用户恢复/保存 UI 偏好快照，并在保存请求带 `X-Fnos-Adapter` 头供 fnOS Host 改写场景的同源校验；2.6.3 起同源凭据由上游原生发送（#72149），2.1.0 已移除 旧 fetch shim。

## 由此确定的方案

- 项目快捷方式：**不写 DB**；使用上游原生“打开一次即成为项目”的行为 + 工作区 `PROJECT-PATHS.md`（真实文本，UI 可见）引导用户复制完整路径；
- 授权目录：fnOS 骨架与网关配置层实现；不声明 data-share、不创建软链；权限使用 OpenCode 原生模型，不注入自定义权限规则；
- 已知限制：OpenCode 文件浏览器过滤软链（上游行为），因此不依赖软链做 UI 快捷入口。

## 变更检查清单（每次发版前）

- [ ] `git diff` 仅涉及允许清单内文件；
- [ ] 未修改 `packages/` 下的上游代码（`packages/opencode-gateway` 除外）；
- [ ] 未对 opencode 二进制/DB 做补丁；
- [ ] 上游版本升级只使用官方发行物（不改上游代码、不重建/改写 UI；2.6.1 起内置于二进制）；x86/arm 归档与二进制哈希均按官方 SHA256SUMS 校验；
- [ ] `dev-check.sh`、`verify-upstream-integrity.sh "" x86|arm`、`verify-fpk.sh` 全部通过（分架构二进制 SHA256/版本、无 `server/ui`、无 patch、元数据一致）。
