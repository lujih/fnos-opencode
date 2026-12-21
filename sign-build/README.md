# 签名构建（sign-build）

当前构建：**2.6.5-1** / OpenCode **2.6.5**（x86 + ARM64）。本目录保存：

- `sign.sh`：签名脚本；从仓库两个架构二进制通过 `scripts/stage-app.sh` staging 后调用 `fnpack` 签名构建；
- `developer.crt`：fnOS 开发者公钥证书（可公开；私钥默认仅在 Root 的 `/root/developer.key`，**绝不入库**）；
- 签名产物：现有上一版 `opencode-fnos-{x86,arm}-v2.6.5-oc-2.6.5-signed.fpk`；`2.6.5-1` 需重新运行签名生成 `opencode-fnos-{x86,arm}-v2.6.5-1-oc-2.6.5-signed.fpk`（生成后本目录出现，不入 git）。

## 用法

Root 终端（默认私钥 `/root/developer.key`、证书本目录 `developer.crt`，默认签 x86 + arm）：

```bash
bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
```

可选参数：`sign.sh [私钥路径] [all|x86|arm] [证书路径]`。脚本先校验 key/cert 是否配对，再分别 staging、签名、`verify-fpk.sh` 校验并输出 SHA256；失败会以非 0 退出。签名前请先确保二进制存在（`./scripts/fetch-upstream.sh 2.6.5 all` 或已有 `.cache` + 已运行）。

- 旧的 `sign-build/apps/` 签名输入缓存已在 2.1.0 移除；不要再把缓存二进制放这里；
- 只签一个架构：`bash sign-build/sign.sh /root/developer.key arm`；
- 产物校验：`./scripts/verify-fpk.sh sign-build/opencode-fnos-{x86,arm}-v2.6.5-1-oc-2.6.5-signed.fpk --require-signature`。
