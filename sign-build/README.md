# 签名构建目录

当前版本：**2.0.2**（上游 OpenCode 2.6.1；Web UI 内置于上游二进制，由网关反代）。本目录保存：
- `sign.sh`：刷新签名输入 → 校验上游二进制 SHA256 / i18n 占位符 / 网关能力 → 导入证书 → 签名构建 → 自动跑 `verify-fpk.sh`；
- `developer.crt`：开发者证书（公钥；私钥仅在 `/root` 或显式传入，不入库）；
- `apps/`：签名输入缓存（上游二进制、应用骨架；**不包含**静态 UI；由 `sign.sh` 从仓库构建产物初始化）；
- `opencode-fnos-x86-v<版本>-oc-2.6.1-signed.fpk`：当前签名包；
- `SHA256SUMS.txt`：签名包校验。

## 签名（Root 终端，推荐私钥不出 /root）

```bash
bash /vol1/@appshare/fn-deepseek-harness/workspace/fn-opencode/fnos-opencode/sign-build/sign.sh
```

先运行 `./scripts/build-fpk.sh` 生成 unsigned 包（同时生成仓库内 `apps/opencode-fnos/app/server/opencode`）；`sign.sh` 会从仓库刷新二进制与元数据。可用 `sign.sh /path/to/developer.key` 指定私钥路径；不要复制/提交/外发私钥。
签名包产出后上传开发者中心 → 解析 → 审核。旧签名包由 `scripts/clean.sh` 清理，只保留当前版本。
