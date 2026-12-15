# Bug report：卸载应用后目录 ACL 未清理（fnOS 1.2.1202）

## 现象

1. 应用 A（第三方 native，`run-as: package`）在「应用设置 → 可访问文件」中授权目录 `/vol1/1000/docker`（读写）；
2. 卸载应用 A；
3. 重新安装应用 A（包用户仍为 uid 968 `opencode-fnos`）；
4. 「可访问文件」显示“暂无授权记录”，但应用进程仍可读写 `/vol1/1000/docker`。

## 证据

```bash
getfattr -d -m - /vol1/1000/docker
# system.trim_acl=0sAQAAAAUAAADPJwAABwAAANsDAAAAAAAABQAAAM83AAAHAAAAyAMAAAAAAAA=
```

解码（little-endian uint32）：`[1, 5, 10191, 7, 987, 0, 5, 14287, 7, 968, 0]`

- `968` = `opencode-fnos`（uid），权限 `7` = rwx → 卸载/重装后仍保留；
- `987` = 另一个应用的授权记录，同样残留；
- 应用设置记录已清空，但目录 xattr 中的 ACL 条目未删除。

## 期望

- 卸载应用或撤销授权时，清理该应用用户（uid）在目录 `system.trim_acl` 中的条目；或提供明确的清理入口/提示；
- 避免“设置页无授权、实际仍可访问”的不一致（隐私/审计风险）。

## 环境

- fnOS 1.2.1202，x86_64；
- 复现应用：Fncode for OpenCode（`opencode-fnos`，native FPK，run-as package）；
- 相关系统组件：应用中心、文件 ACL（`system.trim_acl`）。

## 备注

应用侧通过 fnOS 授权目录/ACL 与 OpenCode 原生权限确认限制 AI 访问；应用不注入自定义权限规则；
但文件浏览 API（fs.list）仍会因系统 ACL 放行而列出旧目录，应用层无法覆盖系统权限。
