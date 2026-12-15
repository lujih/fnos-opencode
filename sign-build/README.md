# 签名构建目录

当前版本：**v1.0.20**（上游 OpenCode 2.5.1）。本目录保存：
- `sign.sh`：刷新签名输入 → 校验上游二进制 SHA256 / i18n 占位符 / 网关能力 → 导入证书 → 签名构建；
- `developer.crt`：开发者证书（公钥；私钥仅在 `/root` 或显式传入，不入库）；
- `apps/`：签名输入缓存（上游二进制、UI、网关、应用骨架）；
- `opencode-fnos-x86-v1.0.20-oc-2.5.1-signed.fpk`：当前签名包；
- `SHA256SUMS.txt`：签名包校验。

## 签名（Root 终端，推荐私钥不出 /root）

```bash
bash sign-build/sign.sh
```

可用 `sign.sh /path/to/developer.key` 指定私钥路径；不要复制/提交/外发私钥。
签名包产出后上传开发者中心 → 解析 → 审核。旧签名包由 `scripts/clean.sh` 清理，只保留当前版本。
