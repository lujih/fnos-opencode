# 获取支持（Support）

## 先自查

1. 阅读 [USER-GUIDE.md](docs/USER-GUIDE.md) 与 [FAQ](docs/USER-GUIDE.md#11-faq)；
2. 查看 [SETTINGS-PERSISTENCE.md](docs/SETTINGS-PERSISTENCE.md)（换网络/清缓存后设置恢复）；
3. 查看 [AUTHORIZED-DIRECTORIES.md](docs/AUTHORIZED-DIRECTORIES.md)（应用读不到 `/vol1` 文件）；
4. 管理员访问 `http(s)://<NAS>:5666/app/opencode-fnos/__gateway/diagnostics` 并查看应用日志：
   `/vol1/@appdata/opencode-fnos/logs/gateway.log`；
5. 搜索已有 Issue，避免重复。

## 提问渠道

- **Bug / 功能建议**：使用 [Issues](https://github.com/lujih/fnos-opencode/issues/new/choose)（请按模板填写版本、fnOS 版本、安装方式、复现步骤、脱敏日志）；
- **安装/配置/使用交流**：如仓库已开启 [Discussions](https://github.com/lujih/fnos-opencode/discussions)，优先在对应分类讨论；
- **安全问题**：不要公开开 Issue，见 [SECURITY.md](SECURITY.md)。

## 提交信息时请附带

| 信息 | 位置 |
| --- | --- |
| FPK 版本 | 应用中心 → 已安装 → 本应用；`manifest` 或 Release 名称 |
| 上游 OpenCode 版本 | 2.6.7 基线为 2.6.7（应用版本与上游同步）（`/__gateway/about`） |
| fnOS 版本 / 平台 | 系统设置/关于；x86 或 ARM64（请注明设备架构） |
| 安装来源 | 应用中心 / GitHub Release（signed/unsigned）/ 源码 |
| 架构与设备 | 例如 x86（Intel/AMD）或 ARM64；请确认安装的 FPK 架构与设备一致 |
| 浏览器与版本 | 例如 Chrome/Edge 120、Firefox 120、Safari 18（2.6.7 最低 Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+；不再要求 JSPI） |
| 复现步骤与期望结果 | — |
| 脱敏日志 | `gateway.log` 片段、`diagnostics` JSON（去掉个人信息/授权目录路径/凭据） |

> 请勿在 Issue 中粘贴 API Key、密码、私钥、个人目录内容或完整设置备份；敏感信息请先脱敏。

## 上游与平台问题

- OpenCode 自身行为/模型/Provider：请先对照上游文档，必要时向 [anomalyco/opencode](https://github.com/anomalyco/opencode) 反馈；
- fnOS 应用中心/ACL/卸载残留：参考 [BUGREPORT-FNOS-ACL.md](docs/BUGREPORT-FNOS-ACL.md)，并联系飞牛官方支持。

## 维护者响应

这是一个社区维护项目，维护者会在能力范围内处理 Issue/PR；紧急安全问题优先。请保持耐心与友善，遵守 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)。
