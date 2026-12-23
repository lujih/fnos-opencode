# 第三方组件声明（Third-Party Notices）

本项目（Fncode for OpenCode）以 MIT 许可发布；以下第三方组件/项目按各自许可分发或引用：

| 组件 | 许可 | 说明 / 链接 |
| --- | --- | --- |
| OpenCode | MIT | 上游 CLI/Server 二进制与 Web UI 源码，原样打包；Copyright (c) Anomaly and OpenCode contributors；<https://github.com/anomalyco/opencode>；许可全文见 [THIRD-PARTY-LICENSES/OpenCode-MIT.txt](THIRD-PARTY-LICENSES/OpenCode-MIT.txt) |
| Bun | MIT | 内置于上游 OpenCode 单文件二进制；Copyright (c) Oven |
| ripgrep | MIT / Unlicense | 内置于上游二进制 |
| node-pty | MIT | 内置于上游二进制 |
| tree-sitter grammars | MIT / Apache-2.0 | 内置于上游二进制（wasm） |
| models.dev 模型数据 | 见上游项目 | 上游内置快照；可关闭目录请求 |
| `@tnnevol/fnos-gateway`（FNOSP/fnos-dsh） | Apache-2.0 | 网关适配层骨架/思路来源；本项目做了修改（反代、设置同步桥、生命周期守护；2.6.1 起无静态托管）；Copyright (c) fnOS DSH contributors；<https://github.com/FNOSP/fnos-dsh>；许可全文见 [THIRD-PARTY-LICENSES/Apache-2.0.txt](THIRD-PARTY-LICENSES/Apache-2.0.txt) |
| fnOS 打包规范/工具 | 飞牛官方 | `fnpack` 与 fnOS 开发者文档；本仓库不包含 fnpack 本体 |

内嵌于上游二进制的 Bun/ripgrep/node-pty/tree-sitter 的 MIT 全文与版权行见 [THIRD-PARTY-LICENSES/Third-Party-MIT.txt](THIRD-PARTY-LICENSES/Third-Party-MIT.txt)（随包副本：`apps/opencode-fnos/app/licenses/Third-Party-MIT.txt`）。

## 说明

- 完整随包声明位于 `apps/opencode-fnos/app/NOTICE`（随 FPK 分发）；
- 本项目**不是** OpenCode/Anomaly 或飞牛官方的官方项目，未获其背书；OpenCode 商标归 Anomaly 所有；
- 若你是权利人并认为本仓库的使用/署名存在问题，请通过 Issue 或 [SECURITY.md](SECURITY.md) 私下渠道联系，我们会及时处理；
- 重新分发 FPK 或本仓库内容时，请保留本项目 `LICENSE`、`THIRD-PARTY-NOTICES.md`、`THIRD-PARTY-LICENSES/` 与 `apps/opencode-fnos/app/NOTICE`。
