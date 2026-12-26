# 签名构建（sign-build）

当前签名产物：**2.6.7-2 / OpenCode 2.6.7**（x86 + ARM64，2026-12-26 Root 签发并已真机安装验证）。本目录保存：

- `sign.sh`：签名脚本；从仓库两个架构二进制通过 `scripts/stage-app.sh` staging 后调用 `fnpack` 签名构建，成功后自动清理旧版本 signed 包（不再归档/备份）；
- `developer.crt`：fnOS 开发者公钥证书（可公开；私钥默认仅在 Root 的 `/root/developer.key`，**绝不入库**）；
- 签名产物（不入 git）：见下表；`sign.sh` 结束时会重写并自检 `SHA256SUMS.txt`（覆盖本目录全部 `.fpk`，裸文件名，可 `sha256sum -c`）；`scripts/clean.sh` 默认不会删除 signed 包。

| 文件 | 说明 |
| --- | --- |
| `opencode-fnos-x86-v2.6.7-2-oc-2.6.7-signed.fpk` | **当前 x86 signed**；132,061,342 B；SHA256 `cf47877ec54c846022c71d546e73c2f317f07dfc53af5c9a23304ee29978a50d` |
| `opencode-fnos-arm-v2.6.7-2-oc-2.6.7-signed.fpk` | **当前 ARM64 signed**；131,234,696 B；SHA256 `47fdf2a0d01a398d32f242a38fdccf58758bed82a7eda7a21f4a467b5a494e18` |

> 不再备份/归档旧版本：`build-fpk.sh` 会自动删除旧 unsigned，`sign.sh` 会自动删除旧 signed；仅保留当前版本。

## 用法

Root 终端（默认私钥 `/root/developer.key`、证书本目录 `developer.crt`，默认签 x86 + arm）：

```bash
bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
```

可选参数：`sign.sh [私钥路径] [all|x86|arm] [证书路径]`。脚本先校验 key/cert 是否配对，再分别 staging、签名、`verify-fpk.sh` 校验并输出 SHA256；失败会以非 0 退出。签名前请先确保二进制存在（`./scripts/fetch-upstream.sh 2.6.7 all` 或已有 `.cache` + 已运行）。

- 旧的 `sign-build/apps/` 签名输入缓存已在 2.1.0 移除；不要再把缓存二进制放这里；
- 只签一个架构：`bash sign-build/sign.sh /root/developer.key arm`；
- 产物校验：`./scripts/verify-fpk.sh sign-build/opencode-fnos-{x86,arm}-v2.6.7-2-oc-2.6.7-signed.fpk --require-signature`。
