# 项目架构（v1.0.20）

> 目标：把**原生 OpenCode**（Bun 单文件发行版 + 官方 Web UI）以**飞牛 fnOS 原生应用（FPK）**方式运行。
> 边界：不改上游代码/二进制/数据库/UI 文件；只做 fnOS 生命周期、统一网关与打包适配；权限与模型配置均使用 OpenCode 原生能力。例外见 [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)。

## 1. 系统总览

![系统架构](diagrams/system-architecture.png)

```mermaid
flowchart LR
  subgraph Client["用户侧"]
    B["fnOS 桌面 / 浏览器<br/>任意网络与访问地址"]
  end

  subgraph FNOS["飞牛 fnOS"]
    NG["fnOS 统一网关<br/>/app/opencode-fnos"]
    AC["应用中心 / 生命周期<br/>cmd/*"]
  end

  subgraph APP["opencode-fnos 应用（run-as: package）"]
    GW["gateway-proxy.mjs<br/>Node 24 · Unix Socket app.sock"]
    UI["静态 UI<br/>server/ui（--base 构建）"]
    OC["opencode serve<br/>Bun 2.5.1 · 127.0.0.1:PORT"]
    WS["私有工作区<br/>TRIM_PKGVAR/workspace"]
    DB[("SQLite / XDG 数据<br/>TRIM_PKGVAR")]
    SNAP[("界面设置快照<br/>PKGVAR/settings/ui-uid.json")]
  end

  AD["/vol1 授权目录<br/>（fnOS ACL）"]
  MP["用户配置的模型服务商<br/>（OpenAI/Anthropic/...）"]

  B -->|HTTPS| NG
  NG -->|"Unix Socket + X-Trim-*"| GW
  AC -->|start/stop/status| GW
  GW -->|静态资源 + 注入适配脚本| UI
  GW -->|"HTTP/WS 反代 + Basic"| OC
  GW <-->|设置快照恢复/保存| SNAP
  OC --> DB
  OC --> WS
  OC -->|"原生权限确认后"| AD
  OC -->|模型 API 请求| MP
  AC -->|spawn/守护/清理| OC
```

## 2. 运行时进程与端口

![运行时进程](diagrams/runtime-processes.png)

```mermaid
flowchart TD
  M["cmd/main start"] --> CHK["环境检查<br/>nodejs_v24 / 密码 / 端口"]
  CHK --> STALE["清理残留 opencode 子进程<br/>upstream.pid + /proc 扫描"]
  STALE --> PORT["端口占用检测<br/>被占则自动切换并持久化"]
  PORT --> GW["启动 gateway-proxy.mjs<br/>监听 target/app.sock"]
  GW --> SUP["UpstreamSupervisor<br/>spawn opencode serve"]
  SUP --> READY["就绪检查 /api/info<br/>最多等待 60s"]
  READY -->|200| OK["cmd/main 返回 0"]
  READY -->|失败| REC["恢复页 / 日志 / 非 0 退出"]

  GW -.->|"status"| ST["检查 gateway.pid + app.sock<br/>（不依赖上游 HTTP）"]
  GW -.->|"stop"| SP["SIGTERM → 等待 → SIGKILL<br/>按 PGID 安全停止，清理 socket/pid/upstream.pid"]
```

| 组件 | 监听 | 说明 |
| --- | --- | --- |
| fnOS 统一网关 | NAS 域名 `/app/opencode-fnos` | 校验 NAS 登录态，转发到 app.sock |
| gateway-proxy.mjs | `target/app.sock`（0700） | 静态 UI + 反代 + 设置同步桥 + 健康检查 |
| opencode serve | `127.0.0.1:${UPSTREAM_PORT}` | 端口自动管理（默认 4096，占用自动切换），持久化于 `PKGETC/settings.env`；升级/重装保留 |
| 终端 PTY / SSE | 经网关同路径反代 | WebSocket 升级由网关透传；Shutdown 关闭长连接 |

网关加固（v1.0.17）：`/__gateway/health` 公开（仅 gateway/upstream 状态）；`about/diagnostics/restart/settings-*` 需管理员；`restart` 与 `ui-settings` 写接口校验同源；`gateway.log` 5MB 轮转；上游子进程剔除 `TRIM_*`/`wizard_*` 环境；`closeAllConnections()` 优雅关闭。

## 3. 请求链路

![请求链路](diagrams/request-flow.png)

```mermaid
sequenceDiagram
  autonumber
  participant U as 浏览器（fnOS 桌面）
  participant N as fnOS 统一网关
  participant G as gateway-proxy.mjs
  participant O as opencode serve

  U->>N: GET /app/opencode-fnos/...
  N->>N: 校验 NAS 会话
  N->>G: 转发（X-Trim-Userid / Isadmin / Username）
  G->>G: 校验 X-Trim-Isadmin=true（健康检查除外）
  alt 页面（index.html）
    G-->>U: 注入 ui-settings-bootstrap.js 的 HTML + CSP
  else 静态资源
    G-->>U: assets / icons / sw.js
  else 设置同步接口
    G->>G: 读/写 PKGVAR/settings/ui-<uid>.json（管理员 + 同源）
  else /api、/auth、/openapi.json
    G->>O: HTTP/WS + Basic（opencode:password）
    O-->>G: JSON / SSE / WebSocket 帧
    G-->>U: 透传响应（SSE 加 keepalive / no-buffering）
  end
```

关键点：
- 浏览器不接触 opencode 服务密码；密码由网关注入 Basic；
- 仅管理员可用：`allUsers=false` + 网关 `X-Trim-Isadmin` 校验；
- 路径转发前按段 percent-encode（修复中文/非 ASCII 文件名 500）；静态/动态路径均拒绝 `..` 与越界；
- WebSocket/SSE 与普通 HTTP 走同一网关前缀，网关负责升级与流式透传；
- 上游 `index.html`/`_assets` 文件不改；适配脚本只在 HTTP 响应中注入。

## 4. 设置同步桥（v1.0.19+）

![设置同步桥](diagrams/settings-sync.png)

OpenCode Web UI 的界面设置存在浏览器 `localStorage`（`settings.v*`、`opencode.global.dat:*`），按 origin（协议+主机+端口）隔离。为使换网络/地址/设备后设置不丢：

1. 网关返回 HTML 时在 `<head>` 插入同源脚本 `GET /__gateway/ui-settings-bootstrap.js`（先于上游脚本执行）；
2. 脚本读取 NAS 快照（按 `X-Trim-Userid` 隔离）并写入 `localStorage`，随后由上游 UI 正常启动；
3. 脚本每秒检查变化并在 `pagehide`/隐藏时补写；`PUT /__gateway/ui-settings`（管理员 + 同源 + 合并写入）保存；
4. 排除敏感/大项：`opencode.global.dat:server`、`opencode.workspace.*`、`opencode.draft.*`、`tips.queue`、`plugin.*`、`command.catalog.*`；
5. 本地为空/被清空时不覆盖 NAS 快照；离线修改标记 `dirty` 后下次上传；多设备最后写入为准；
6. 手动备份/迁移页保留：`/__gateway/settings-backup`。

细节见 [SETTINGS-PERSISTENCE.md](SETTINGS-PERSISTENCE.md)。

## 5. 生命周期

![生命周期](diagrams/lifecycle.png)

```mermaid
flowchart LR
  subgraph Install["安装"]
    I1["install_init<br/>磁盘空间检查"] --> I2["install_callback<br/>目录/密码/workspace/default-project/端口"]
  end
  subgraph Upgrade["升级"]
    U1["upgrade_init<br/>停止 + 备份 SQLite"] --> U2["upgrade_callback<br/>默认项目 + 保留端口"]
  end
  subgraph Config["配置变更"]
    C1["config_callback<br/>保留端口（无向导字段）"] --> C2["fnOS 自动重启应用"]
  end
  subgraph Uninstall["卸载"]
    D1["uninstall_init<br/>停止服务"] --> D2["uninstall_callback<br/>keep/remove 数据"]
  end
  I2 --> S["main start"]
  U2 --> S
  C2 --> S
```

- 安装/配置/升级向导只保留说明与卸载数据选项；模型/Provider 在应用内配置，端口自动管理；
- `upgrade_init` 备份 SQLite/凭据到 `PKGVAR/backups/`（保留最近 2 份）；`upgrade_callback` 保留会话/配置/工作区/端口；
- 升级/重装/配置保存均不重置已有端口；`install_callback` 重装时保留已有 `settings.env`。

## 6. 数据与权限边界

| 路径 / 资源 | 用途 | 生命周期 |
| --- | --- | --- |
| `TRIM_PKGETC`（`/vol1/@appconf/opencode-fnos`） | 服务密码、`settings.env`（端口） | 卸载删除 |
| `TRIM_PKGVAR`（`/vol1/@appdata/opencode-fnos`） | SQLite/XDG、workspace、日志、备份、**settings 快照** | 卸载默认保留（可选删除） |
| `TRIM_PKGTMP` | 临时文件 | 可清理 |
| `TRIM_PKGHOME` | 应用用户 HOME | 卸载删除 |
| `/vol1/...` 用户目录 | 通过 fnOS「授权目录」由用户显式授权 | 应用不删除 |

安全边界：
- 应用进程以包用户运行（非 root）；opencode 仅监听 `127.0.0.1`；网关仅监听 Unix Socket；
- 文件访问：fnOS 授权目录 + 系统 ACL 决定 OS 级可访问范围；OpenCode 权限使用**原生 allow/ask/deny**（敏感操作由界面确认），应用不注入自定义权限规则；
- 模型配置：**完全在应用内 OpenCode 设置中完成**；Provider/API Key 由 OpenCode 原生存储在 `PKGVAR` 内；
- 设置快照：`PKGVAR/settings/ui-<uid>.json`（0600，仅管理员通过网关读写；不含 Provider 密钥/服务器连接凭据）；
- 不声明 `data-share`、不创建软链、不开放公网端口。

## 7. 仓库结构

```text
fnos-opencode/
├── apps/opencode-fnos/          # FPK 打包输入
│   ├── manifest                 # appname/version/platform/依赖/入口
│   ├── config/{privilege,resource}
│   ├── cmd/                     # 9 个生命周期脚本
│   ├── wizard/{install,config,upgrade,uninstall}
│   ├── i18n/{zh-CN,en-US}
│   ├── app/ui/                  # 统一网关入口配置 + 图标
│   ├── app/server/              # 小文件元数据 + 网关源码副本；二进制/UI 按需从 sign-build 引导
│   ├── ICON.PNG / ICON_256.PNG
│   └── LICENSE
├── packages/opencode-gateway/   # 零依赖 ESM 网关适配层（源码）
├── scripts/                     # fetch-upstream / build-ui / build-fpk / verify-fpk / dev-check / clean
├── sign-build/                  # sign.sh + 证书 + 签名输入缓存 apps/ + 最新签名包
├── dist/                        # 最新 unsigned 包 + SHA256SUMS
├── docs/                        # 文档（见 README 索引）
└── .github/workflows/ci.yml     # 静态检查
```

## 8. 构建与发布流水线

![构建发布](diagrams/release-pipeline.png)

```mermaid
flowchart LR
  UP["上游 opencode 2.5.1<br/>Bun 单文件二进制"] --> ASM
  UISRC["上游 Web UI 源码"] -->|"bun install + bun run build --base=/app/opencode-fnos/"| UIB["server/ui"]
  GW["packages/opencode-gateway/gateway-proxy.mjs"] --> ASM
  SKEL["apps/opencode-fnos 骨架"] --> ASM
  UIB --> ASM["组装 app/server"]
  ASM --> CHECK["dev-check + 上游一致性校验<br/>+ UPSTREAM-INFO.json + UI index 哈希"]
  CHECK --> BUILD["fnpack build --nosign"]
  BUILD --> UNSIGNED["dist/*-unsigned.fpk"]
  UNSIGNED --> SIGN["sign-build/sign.sh<br/>校验 SHA256/i18n → fnpack cert import + build"]
  SIGN --> SIGNED["*-signed.fpk"]
  SIGNED --> UPLOAD["开发者中心上传 → 解析 → 审核 → 发布上线"]
```

版本与基线：
- FPK 版本独立三段式（当前 `1.0.20`）；上游基线 `2.5.1` 写入 manifest desc/changelog/`server/BASELINE`；
- 上游基线变更按 major 处理；商店更新按里程碑（非每周跟随）；
- `--nosign` 仅本地调试；上架必须开发者证书签名；
- 签名输入缓存位于 `sign-build/apps/`；仓库不保留重复二进制/UI，`build-fpk.sh` 自动从该处引导并重新生成 `BUILD-INFO`/`UPSTREAM-INFO`。

## 9. 本机运行时自适应

`cmd/main`、`install_callback`、`upgrade_callback` 在 PATH 前部尝试加入：

```text
/var/apps/git/target/bin
/var/apps/python314/target/bin
/var/apps/python312/target/bin
```

存在则优先使用（Git 2.56 / Python 3.14 等），不存在回退系统命令（Git 2.39 / Python 3.11）。不声明 `install_dep_apps` 强依赖，官方环境仍可安装运行。

## 10. 关键设计决策

1. **不 fork 上游**：上游是 Bun 单文件发行版；UI 子路径通过官方 `--base` 构建期参数解决；
2. **网关适配层独立**：零依赖 Node ESM，负责静态托管、反代、WS/SSE、Basic 注入、管理员校验与上游守护；
3. **原生优先**：权限、模型/Provider 配置均使用 OpenCode 原生能力；
4. **设置同步桥**：不改上游文件，网关响应注入适配脚本 + NAS 按用户快照，解决 localStorage 按 origin 隔离问题；
5. **安全默认**：非 root、仅回环、统一网关、仅管理员；文件边界由 fnOS 授权目录 + ACL；无公网端口、无 data-share；
6. **可恢复**：启动清理残留子进程、端口被占自动切换、恢复页/健康检查、升级前备份 SQLite、日志轮转、进程组安全停止。

## 11. 相关文档

- [STATUS.md](STATUS.md) · [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md) · [ADAPTER-BOUNDARY.md](ADAPTER-BOUNDARY.md)
- [SETTINGS-PERSISTENCE.md](SETTINGS-PERSISTENCE.md) · [USER-GUIDE.md](USER-GUIDE.md)
- [SECURITY.md](SECURITY.md) · [PRIVACY.md](PRIVACY.md) · [AUTHORIZED-DIRECTORIES.md](AUTHORIZED-DIRECTORIES.md)
- [VALIDATION.md](VALIDATION.md) · [ADAPTER-REVIEW.md](ADAPTER-REVIEW.md) · [STORE-SUBMISSION.md](STORE-SUBMISSION.md)
