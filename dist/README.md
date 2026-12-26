# dist（构建产物，不入 git）

当前只保留 **2.6.7-2** 的 unsigned 测试包（`build-fpk.sh` 成功后自动清理旧版本 unsigned，不再备份/归档旧版本）：

| 文件 | 说明 |
| --- | --- |
| `opencode-fnos-x86-v2.6.7-2-oc-2.6.7-unsigned.fpk` | **当前 x86 unsigned**；132,057,765 B；SHA256 `8db814742f05792b7e5b456330c674d22b88c76e3d13b948289aecd25b7717a8` |
| `opencode-fnos-arm-v2.6.7-2-oc-2.6.7-unsigned.fpk` | **当前 ARM64 unsigned**；131,228,217 B；SHA256 `51acaac06698eec7eb79fe6422d359651477fc2df626b1eda81e8e2ded9b1e28` |
| `SHA256SUMS.txt` | 上述两个包的 SHA256（裸文件名，可在同目录 `sha256sum -c`） |

- GitHub Release 按当前决定只提供 unsigned 测试包；可安装的 signed 包只在本地 `sign-build/` 保留当前版本（不入 git）。
- 2.6.7-2：修复 2.6.7-1 的设置跨地址同步回归；详见 [../CHANGELOG.md](../CHANGELOG.md) 与 [../docs/VALIDATION.md](../docs/VALIDATION.md) §20。
- 浏览器：Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+（上游 2.6.4+ 不再要求 JSPI）。
- ARM64 包仅做交叉校验（哈希、ELF AArch64、FPK 结构），未在 ARM 真机运行；商店不应在没有 ARM 设备的验证结果时提交 ARM 包。
