# dist（构建产物，不入 git）

当前保留的 unsigned 测试包：**2.6.7-1**（当前，B0–B3 适配层修复）+ **2.6.6-2**（真机已验证“终端无法打开”修复的上一版，回滚用）。**2.6.7-1 尚未签名**；商店可提交的 signed 包仍为 `sign-build/` 中的 2.6.7。

| 文件 | 说明 |
| --- | --- |
| `opencode-fnos-x86-v2.6.7-1-oc-2.6.7-unsigned.fpk` | x86 unsigned；132,057,187 B；SHA256 `42a770f9e13835a9268178d568ed4daec5f1f04a3e8ee5d220206003d1b62951` |
| `opencode-fnos-arm-v2.6.7-1-oc-2.6.7-unsigned.fpk` | ARM64 unsigned；131,231,476 B；SHA256 `6293ac03d5b2e3a69ba988482307a71c3583a561bc31fc66d49d6a8ba6a95f03` |
| `opencode-fnos-x86-v2.6.6-2-oc-2.6.6-unsigned.fpk` | x86 unsigned（上一版，回滚用）；132,615,788 B；SHA256 `2944bb5f089155ab0abaee9ad2d966dbe3fac8f682fc9a09bdadcb4785463077` |
| `opencode-fnos-arm-v2.6.6-2-oc-2.6.6-unsigned.fpk` | ARM64 unsigned（上一版）；131,784,922 B；SHA256 `397c051409faed9292e3295302b464b491f272ee976b754f9007892993b35a3b` |
| `SHA256SUMS.txt` | 上述四个包的 SHA256（裸文件名，可在同目录 `sha256sum -c`） |

- GitHub Release 按当前决定只提供 unsigned 测试包；可安装的 signed 包由维护者在 `sign-build/` 本地签发，不进入 git。
- 2.6.7：同步 OpenCode 2.6.7，保留 2.6.6-2 的网关 POST 同源判定修复；详见 [../CHANGELOG.md](../CHANGELOG.md) 与 [../docs/VALIDATION.md](../docs/VALIDATION.md) §18。
- 浏览器：Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（上游 2.6.4+ 不再要求 JSPI）。
- ARM64 包仅做交叉校验（哈希、ELF AArch64、FPK 结构），未在 ARM 真机运行；商店不应在没有 ARM 设备的验证结果时提交 ARM 包。
