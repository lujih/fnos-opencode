# dist（构建产物，不入 git）

当前保留的 unsigned 测试包：**2.6.7**（当前）+ **2.6.6-2**（真机已验证“终端无法打开”修复的上一版，待 2.6.7 真机复验后再清理）。

| 文件 | 说明 |
| --- | --- |
| `opencode-fnos-x86-v2.6.7-oc-2.6.7-unsigned.fpk` | x86 unsigned（由 HEAD 重建）；132,056,544 B；SHA256 `fd873ff5405716949a94838e72a83356751d942e8f0174509c83d7d22a11ff5b` |
| `opencode-fnos-arm-v2.6.7-oc-2.6.7-unsigned.fpk` | ARM64 unsigned（由 HEAD 重建）；131,230,691 B；SHA256 `9d32aa10102a52e33533058ffedc5a6a7776df769bc8fe9dea302afa457e9604` |
| `opencode-fnos-x86-v2.6.6-2-oc-2.6.6-unsigned.fpk` | x86 unsigned（上一版，回滚用）；132,615,788 B；SHA256 `2944bb5f089155ab0abaee9ad2d966dbe3fac8f682fc9a09bdadcb4785463077` |
| `opencode-fnos-arm-v2.6.6-2-oc-2.6.6-unsigned.fpk` | ARM64 unsigned（上一版）；131,784,922 B；SHA256 `397c051409faed9292e3295302b464b491f272ee976b754f9007892993b35a3b` |
| `SHA256SUMS.txt` | 上述四个包的 SHA256（裸文件名，可在同目录 `sha256sum -c`） |

- GitHub Release 按当前决定只提供 unsigned 测试包；可安装的 signed 包由维护者在 `sign-build/` 本地签发，不进入 git。
- 2.6.7：同步 OpenCode 2.6.7，保留 2.6.6-2 的网关 POST 同源判定修复；详见 [../CHANGELOG.md](../CHANGELOG.md) 与 [../docs/VALIDATION.md](../docs/VALIDATION.md) §18。
- 浏览器：Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（上游 2.6.4+ 不再要求 JSPI）。
- ARM64 包仅做交叉校验（哈希、ELF AArch64、FPK 结构），未在 ARM 真机运行；商店不应在没有 ARM 设备的验证结果时提交 ARM 包。
