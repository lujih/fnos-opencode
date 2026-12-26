# dist（构建产物，不入 git）

当前保留的 unsigned 测试包：**2.6.7-2**（当前，设置同步回归修复）+ **2.6.7-1**（设置同步回归，仅历史）+ **2.6.6-2**（回滚用）。**2.6.7-2 尚未签名**；2.6.7-1 signed 已签发但存在设置同步回归，不建议使用/上架。

| 文件 | 说明 |
| --- | --- |
| `opencode-fnos-x86-v2.6.7-2-oc-2.6.7-unsigned.fpk` | **当前 x86 unsigned**；132,057,765 B；SHA256 `8db814742f05792b7e5b456330c674d22b88c76e3d13b948289aecd25b7717a8` |
| `opencode-fnos-arm-v2.6.7-2-oc-2.6.7-unsigned.fpk` | **当前 ARM64 unsigned**；131,228,217 B；SHA256 `51acaac06698eec7eb79fe6422d359651477fc2df626b1eda81e8e2ded9b1e28` |
| `opencode-fnos-x86-v2.6.7-1-oc-2.6.7-unsigned.fpk` | 历史 x86 unsigned（设置同步回归）；132,057,329 B；SHA256 `1c116947eafde802eeae243f7b06b11677f6819b5b7a0682b2b65a80501273a0` |
| `opencode-fnos-arm-v2.6.7-1-oc-2.6.7-unsigned.fpk` | 历史 ARM64 unsigned（设置同步回归）；131,231,622 B；SHA256 `bb40831ad7c78b509d5dcae9f384cc2eaad27b6c5f7e5da28e6e2a3f3605e07e` |
| `opencode-fnos-x86-v2.6.6-2-oc-2.6.6-unsigned.fpk` | x86 unsigned（上一版，回滚用）；132,615,788 B；SHA256 `2944bb5f089155ab0abaee9ad2d966dbe3fac8f682fc9a09bdadcb4785463077` |
| `opencode-fnos-arm-v2.6.6-2-oc-2.6.6-unsigned.fpk` | ARM64 unsigned（上一版）；131,784,922 B；SHA256 `397c051409faed9292e3295302b464b491f272ee976b754f9007892993b35a3b` |
| `SHA256SUMS.txt` | 上述六个包的 SHA256（裸文件名，可在同目录 `sha256sum -c`） |

- GitHub Release 按当前决定只提供 unsigned 测试包；可安装的 signed 包由维护者在 `sign-build/` 本地签发，不进入 git。
- 2.6.7-2：修复 2.6.7-1 的设置跨地址同步回归；详见 [../CHANGELOG.md](../CHANGELOG.md) 与 [../docs/VALIDATION.md](../docs/VALIDATION.md) §20。
- 浏览器：Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（上游 2.6.4+ 不再要求 JSPI）。
- ARM64 包仅做交叉校验（哈希、ELF AArch64、FPK 结构），未在 ARM 真机运行；商店不应在没有 ARM 设备的验证结果时提交 ARM 包。
