# 签名构建（sign-build）

当前签名产物：**2.6.7-1 / OpenCode 2.6.7**（x86 + ARM64，2026-12-23 Root 签发；**存在设置同步回归，不建议上架**）。**2.6.7-2 已构建 unsigned，待 Root 签发**。本目录保存：

- `sign.sh`：签名脚本；从仓库两个架构二进制通过 `scripts/stage-app.sh` staging 后调用 `fnpack` 签名构建；
- `developer.crt`：fnOS 开发者公钥证书（可公开；私钥默认仅在 Root 的 `/root/developer.key`，**绝不入库**）；
- 签名产物（不入 git）：见下表；`sign.sh` 结束时会重写并自检 `SHA256SUMS.txt`（覆盖本目录全部 `.fpk`，裸文件名，可 `sha256sum -c`）；`scripts/clean.sh` 默认不会删除 signed 包。

| 文件 | 说明 |
| --- | --- |
| `opencode-fnos-x86-v2.6.7-1-oc-2.6.7-signed.fpk` | 历史 x86 signed（设置同步回归）；132,061,137 B；SHA256 `892d4624e80fa56cf05a7833012941c17384136753bdb5eb1c2b9eaf42029d20` |
| `opencode-fnos-arm-v2.6.7-1-oc-2.6.7-signed.fpk` | 历史 ARM64 signed（设置同步回归）；131,233,101 B；SHA256 `db3015d6341486e61fe730ea41a7d2b9a673c95f99940e3d45ef3abf0f531a81` |
| `opencode-fnos-x86-v2.6.7-oc-2.6.7-signed.fpk` | 历史 x86 signed；132,056,939 B；SHA256 `a89c4ee1f604957a1e1304a7b5aa38970ea08c3610d58909456f7dbb1065418a` |
| `opencode-fnos-arm-v2.6.7-oc-2.6.7-signed.fpk` | 历史 ARM64 signed；131,234,113 B；SHA256 `f5c57dda853c9533ec1859f310f6d19a235b9e9fb486a7354010135eb62a085d` |
| `opencode-fnos-x86-v2.6.6-oc-2.6.6-signed.fpk` | 历史 x86 signed；132,620,660 B；SHA256 `2e031874fdf6d6054235eef1bb38558fdd6131d13065a9e33646fa64c213973a` |
| `opencode-fnos-arm-v2.6.6-oc-2.6.6-signed.fpk` | 历史 ARM64 signed；131,785,835 B；SHA256 `8b48b33ad05dc5979939227d421b1ac7023526d2419bd85d55d250dca91d4fad` |
| `opencode-fnos-x86-v2.6.5-oc-2.6.5-signed.fpk` | 历史 x86 signed；132,179,287 B；SHA256 `695c74216bdb4c3917aaeaaaa4257b48151cbe5b8a785f0840ce9e1f9cbff5e2` |
| `opencode-fnos-arm-v2.6.5-oc-2.6.5-signed.fpk` | 历史 ARM64 signed；131,334,312 B；SHA256 `9e3b8fd3a09b84ec85c2159963ee3cb7a2790e9ff9214de67ff1a1ae582b7ca2` |

> 历史签名包因私钥不可再生而保留；确认不再需要时可手动删除（先更新 `SHA256SUMS.txt`）。

## 用法

Root 终端（默认私钥 `/root/developer.key`、证书本目录 `developer.crt`，默认签 x86 + arm）：

```bash
bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
```

可选参数：`sign.sh [私钥路径] [all|x86|arm] [证书路径]`。脚本先校验 key/cert 是否配对，再分别 staging、签名、`verify-fpk.sh` 校验并输出 SHA256；失败会以非 0 退出。签名前请先确保二进制存在（`./scripts/fetch-upstream.sh 2.6.7 all` 或已有 `.cache` + 已运行）。

- 旧的 `sign-build/apps/` 签名输入缓存已在 2.1.0 移除；不要再把缓存二进制放这里；
- 只签一个架构：`bash sign-build/sign.sh /root/developer.key arm`；
- 产物校验：`./scripts/verify-fpk.sh sign-build/opencode-fnos-{x86,arm}-v2.6.7-1-oc-2.6.7-signed.fpk --require-signature`；2.6.7-2 签名后改查 `v2.6.7-2`。
