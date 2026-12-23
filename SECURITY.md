# 安全策略（Security Policy）

## 报告漏洞

**请不要在公开 Issue 中披露安全问题。** 请通过以下私下渠道联系维护者：

- GitHub 仓库 **Security → Report a vulnerability**（Security Advisories，推荐）；
- 如无法使用，请通过仓库维护者公开资料中的联系方式私下联系，并注明 `SECURITY`。

报告请尽量包含：影响版本、复现步骤、影响范围、可能的缓解方式；请勿附带真实 API Key/私钥/个人文件内容（可用脱敏示例）。

## 支持版本

| 版本 | 支持 |
| --- | --- |
| 2.6.7（当前，基于 OpenCode 2.6.7） | ✅ 接受安全修复 |
| 2.6.6、2.6.6-1、2.6.6-2（基于 OpenCode 2.6.6） | ⚠️ 请升级到 2.6.7 |
| 2.6.5-1 及更早 | ⚠️ 请升级到 2.6.7 |
| 2.2.0 及更早 | ❌ 请升级到最新版本 |

## 范围

In scope：

- `gateway-proxy.mjs`（鉴权、路径、CSRF、设置同步、上游 UI/API 反代、WS、HTML 响应注入、命令/日志）；
- `apps/opencode-fnos/cmd/*` 生命周期脚本（权限、路径、停止/清理、备份/卸载）；
- 打包与签名脚本、设置快照读写、环境变量脱敏；
- fnOS 适配层引入的权限/凭据/数据边界问题。

Out of scope（请反馈给上游或对应项目）：

- OpenCode 自身或其依赖的漏洞 → [anomalyco/opencode](https://github.com/anomalyco/opencode) Security；
- Bun / ripgrep / node-pty / tree-sitter / models.dev 等第三方组件；
- fnOS 平台/ACL/卸载残留问题（可参考 [docs/BUGREPORT-FNOS-ACL.md](docs/BUGREPORT-FNOS-ACL.md)）；
- 用户自行安装的插件/MCP、自行配置的模型服务商、用户授权目录内的数据；
- 因用户自行暴露公网/反向代理、使用弱密码、将管理员账号共享给他人导致的问题。

## 已知安全设计

- 非 root、opencode 仅监听 `127.0.0.1`、网关仅 Unix Socket；仅管理员入口；
- 设置同步接口仅管理员 + 同源可写；快照按用户隔离、0600、排除 Provider 凭据/服务器连接；
- 不修改上游源码/二进制/UI 文件；构建/签名前校验哈希；
- 详细控制与审计步骤见 [docs/SECURITY.md](docs/SECURITY.md)，数据流见 [docs/PRIVACY.md](docs/PRIVACY.md)。

## 凭据与密钥

- 开发者私钥仅由维护者在离线/受控环境保管，**绝不应提交到仓库或传给贡献者**；
- 若怀疑私钥泄露，请立即在 fnOS 开发者中心吊销/更换证书，并重新签名发布；
- 发现仓库/Release 中意外包含密钥，请按上述私下渠道报告。
