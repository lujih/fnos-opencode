# 项目架构（v2.6.7 · OpenCode 2.6.7）

> 目标：把**原生 OpenCode** 以**飞牛 fnOS 原生应用（FPK）**方式运行。
> 2.6.1 起上游 Web UI（Rune，Wasm）已内置于上游二进制并由 `opencode serve` 直接提供；本项目网关只做统一前缀反代、鉴权与设置同步适配。2.6.3 起上游原生发送同源凭据，2.1.0 已移除临时凭据 shim；2.6.4 起 Web UI 支持标准 async WebAssembly（Chrome/Edge 114+、Firefox 112+、Safari/iOS 17.4+，不再要求 JSPI）；同时支持 x86 与 ARM64 分架构打包；当前同步 OpenCode 2.6.7。
> 边界：不改上游源码/二进制/数据库/UI 文件；仅保留两个打包/适配例外（见 [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md)）。

## 1. 系统总览

![系统架构](diagrams/system-architecture.png)

```mermaid
flowchart LR
  subgraph Client["用户侧"]
    B["fnOS 桌面 / 浏览器<br/>Chrome/Edge 114+ · Firefox 112+ · Safari 17.4+"]
  end
  subgraph FNOS["飞牛 fnOS"]
    NG["fnOS 统一网关<br/>/app/opencode-fnos"]
    AC["应用中心 / 生命周期<br/>cmd/*"]
  end
  subgraph APP["opencode-fnos 应用（run-as: package）"]
    GW["gateway-proxy.mjs<br/>Node 24 · app.sock<br/>UI/API 反代 + 设置同步/CSRF"]
    SNAP[("UI 设置快照<br/>PKGVAR/settings/ui-uid.json")]
    OC["opencode serve 2.6.7<br/>Bun 单文件（x86/arm64）· 127.0.0.1:PORT"]
    UI["内置 Rune Web UI<br/>boot.js / app_bg.wasm / snippets / sw.js"]
    DB[("SQLite / XDG 数据<br/>TRIM_PKGVAR")]
    WS["私有工作区<br/>TRIM_PKGVAR/workspace"]
  end
  AD["/vol1 授权目录<br/>（fnOS ACL）"]
  MP["用户配置的模型服务商"]

  B -->|HTTPS| NG
  NG -->|"Unix Socket + X-Trim-*"| GW
  AC -->|start/stop/status| GW
  GW <-->|"core API、WS/SSE + Basic；HTML 响应注入脚本"| OC
  GW <-->|按用户快照恢复/保存| SNAP
  OC --- UI
  OC --> DB
  OC --> WS
  OC -->|"原生权限确认后"| AD
  OC -->|模型 API 请求| MP
  AC -->|"spawn / 守护 / 清理"| OC
```

## 2. 运行时进程与端口

![运行时进程](diagrams/runtime-processes.png)

```mermaid
flowchart TD
  M["cmd/main start"] --> CHK["环境检查<br/>nodejs_v24 / 密码 / 端口"]
  CHK --> STALE["清理残留 opencode 子进程<br/>upstream.pid + /proc 扫描"]
  STALE --> PORT["端口占用检测<br/>被占则自动切换并持久化"]
  PORT --> GW["启动 gateway-proxy.mjs<br/>监听 target/app.sock"]
  GW --> SUP["UpstreamSupervisor<br/>spawn opencode serve（2.6.7）"]
  SUP --> READY["就绪检查 /api/info<br/>最多等待 60s"]
  READY -->|200| OK["cmd/main 返回 0"]
  READY -->|失败| REC["恢复页 / 日志 / 非 0 退出"]

  GW -.->|"status"| ST["检查 gateway.pid + app.sock<br/>（不依赖上游 HTTP）"]
  GW -.->|"stop"| SP["SIGTERM → 等待 → SIGKILL<br/>按 PGID 安全停止，清理 socket/pid/upstream.pid"]
```

| 组件 | 监听 | 说明 |
| --- | --- | --- |
| fnOS 统一网关 | NAS 域名 `/app/opencode-fnos` | 校验 NAS 登录态，转发到 `app.sock`（注入 `X-Trim-*`） |
| gateway-proxy.mjs | `target/app.sock`（0700） | 上游 UI/API/WS 反代 + 设置同步桥 + 本地管理路由 + 守护 |
| opencode serve | `127.0.0.1:${UPSTREAM_PORT}` | 2.6.7 单文件二进制（x86 或 arm64）；**自带 Rune Web UI**；端口自动管理并持久化于 `PKGETC/settings.env`，升级/重装保留 |
| 上游 Web UI | 由 `opencode serve` 在 `/` 提供，经网关 `/app/opencode-fnos/` 反代 | `boot.js`、`app.js`、`app_bg.wasm`、`snippets/*`、`sw.js` 等；使用相对 URL，适合子路径挂载 |

- **浏览器要求**：上游 2.6.4+ Rune Web UI 使用标准 async WebAssembly，不再要求 JSPI；最低 Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iPhone/iPad 需 iOS 17.4+）。低于该版本可能显示上游“不支持的浏览器”提示。
- **上游运行时配置（2.0.3 起）**：上游进程通过 `OPENCODE_CONFIG_CONTENT` 获得 `{"update":"disable","experimental":{"session_asset":true}}`：禁用自更新；启用 2.6.x 默认关闭的会话资产索引，使会话媒体面板（`/api/experimental/session/:id/asset`）可用（未启用时返回 503“无法加载会话媒体”）。不改上游文件。
- **同源凭据（2.6.3 原生，2.6.7 保留）**：Web UI 原生以 `credentials: same-origin` 发送 API/SSE/WS/媒体请求（上游 #72149），fnOS 会话 Cookie 可被统一网关识别并注入 `X-Trim-*`；2.1.0 移除了 2.0.1 的 `window.fetch` 凭据 shim。
- **反向代理会话过期修复（2.6.4）**：上游修复同源反向代理/SSO 会话过期后 Web UI 卡在连接服务器的问题，并新增页面导航 network-first 策略；对 fnOS 统一网关会话失效/恢复更友好。
- **分架构打包**：构建脚本对 x86 / arm 各自 staging，manifest `platform` 分别为 `x86` / `arm`，并只携带对应上游二进制；两者共用同一网关与前端适配。
- **会话媒体**：资产索引列出会话引用的图片/视频/音频/文档；内容由 OpenCode 原生 API 提供，经网关管理员鉴权、Basic 注入后访问。
- **网关加固**：`/__gateway/health` 公开；`about/diagnostics/restart/settings-*` 需管理员；`restart` 与设置写接口校验同源；`gateway.log` 5MB 轮转；上游子进程剔除 `TRIM_*`/`wizard_*`；`closeAllConnections()` 优雅关闭。
- **无静态 UI 产物**：FPK 内仅 `server/opencode`、`server/gateway-proxy.mjs`、元数据；不再有 `server/ui`。
- **分架构产物**：x86 与 arm 各自独立 FPK（`opencode-fnos-x86-*` / `opencode-fnos-arm-*`）；ARM 包只更换上游二进制与 manifest `platform`，网关/骨架/文档一致。

## 3. 请求链路

![请求链路](diagrams/request-flow.png)

```mermaid
sequenceDiagram
  autonumber
  participant U as 浏览器（fnOS 桌面）
  participant N as fnOS 统一网关
  participant G as gateway-proxy.mjs
  participant O as opencode serve 2.6.7

  U->>N: GET /app/opencode-fnos/...
  N->>N: 校验 NAS 会话并注入 X-Trim-*
  N->>G: 转发（X-Trim-Userid / Isadmin / Username）
  G->>G: 校验 X-Trim-Isadmin=true（/__gateway/health 除外）
  alt /__gateway/* 本地路由
    G-->>U: 健康/关于/诊断/重启/设置同步接口
  else 浏览器导航到无斜杠挂载路径
    G-->>U: 308 → /app/opencode-fnos/（相对 URL 正确解析）
  else 页面 GET（Accept: text/html 或 / 或 *.html）
    G->>O: GET / + Basic（强制 identity 编码）
    O-->>G: 上游 index HTML
    G->>G: 在 <html>/<head> 后注入同源设置同步脚本，重算长度
    G-->>U: 注入后的 HTML + 上游 CSP（不改磁盘/二进制）
  else 静态资源（boot.js / wasm / snippets / sw.js / icons…）
    G->>O: GET /path + Basic（透传 Accept-Encoding）
    O-->>G: 压缩或未压缩资源
    G-->>U: 透传（含 content-encoding / content-length）
  else /api、/auth、/openapi.json（HTTP/WS/SSE）
    G->>O: HTTP/WS + Basic（identity，Origin 规范为 loopback）
    O-->>G: JSON / SSE / WebSocket 帧
    G-->>U: 透传（SSE 加 keepalive / no-buffering）
  end
```

关键点：
- **设置写入的同源校验（2.0.2）**：fnOS 统一网关会改写 Host（nginx `Host $host` 会去掉端口）；2.0.1 直接比较 Origin 与 Host 导致设置保存被误拒（403），设置从未写入 NAS。2.0.2 在 `__gateway/ui-settings`/`restart` 接受浏览器无法伪造的 `Sec-Fetch-Site: same-origin`、适配脚本附带的 `X-Fnos-Adapter` 请求头（跨源需 CORS 预检而网关不授权）、或 Origin/Referer 同源且 Referer 位于应用前缀下；跨站/同站异源请求仍拒绝并记录日志；
- **同源凭据（上游 2.6.3 原生，2.6.7 回归）**：2.6.1 的 Rune UI 曾以 `credentials: "omit"` 发送同源 API 请求，导致 fnOS 会话 Cookie 不生效（我们 2.0.1 曾用注入脚本临时修复）；**OpenCode 2.6.3 已原生改为 `same-origin`（#72149）**，2.1.0 因此移除该 shim。2.6.7 经隔离网关 + Chromium 1255 CDP（双 origin）验证：无 4xx/5xx、0 console 错误；设置跨地址同步 `applied=true`；
- 浏览器不接触 opencode 服务密码；密码由网关注入 Basic（对 UI 资源、API、WebSocket 升级全部适用）；
- 仅管理员可用：`allUsers=false` + 网关 `X-Trim-Isadmin` 校验；
- 路径解码校验 + 转发前按段 percent-encode（非 ASCII 路径不再 500）；拒绝 `..`/反斜杠/NUL；
- 上游 HTML 无显式 `<head>` 标签时，注入脚本插入在 `<html …>` 之后，仍会先于 `boot.js` 执行；
- 2.6.x 的内置 UI 使用相对 URL；`GET /app/opencode-fnos`（无尾斜杠）由网关 308 到 `/app/opencode-fnos/`，避免 `boot.js` 等相对路径解析到上一级；
- 静态资源保留浏览器 `Accept-Encoding`，Wasm/JS 可经上游压缩传输；API 与 HTML 使用 identity（SSE 稳定、HTML 可注入）。

## 4. 设置同步桥（2.6.x 适配）

![设置同步桥](diagrams/settings-sync.png)

**问题**：OpenCode 界面设置保存在浏览器 `localStorage`，按 origin（协议 + 主机 + 端口）隔离；换网络/地址后新 origin 读到默认值。

**2.6.x 存储模型（Rune Web UI）**：
- 全局 UI 设置仍写入 `localStorage` 的 `opencode.global.dat:<key>`（如 `settings.v3`、`rune.settings`、`layout`、`theme`、`language` 等）；
- 旧版 2.5.1 的裸 `settings.v3` 会在 2.6.x 首次打开时被上游迁移为 `opencode.global.dat:settings.v3`；
- 其他键：`opencode.settings:*`（窗口/引导/迁移标记）、`opencode.window.browser.<hash>.dat:*`（按服务器 URL 哈希隔离的窗口标签/侧栏/路由状态）、`opencode.tabs.live.<hash>`、`rune.*` 缓存；草稿/预览等文档类数据转存 IndexedDB。

**适配层做法（不改上游文件）**：
1. 网关返回的 HTML 头部注入同源 `<script src="/app/opencode-fnos/__gateway/ui-settings-bootstrap.js"></script>`（先于 `boot.js` 执行）；
2. 注入脚本先从 NAS 快照（`PKGVAR/settings/ui-<uid>.json`，按 `X-Trim-Userid` 隔离，0600）恢复可同步键到 `localStorage`；若本地遗留 `dirty` 标记但 NAS 快照时间戳更新（例如多个地址各自失败的旧状态），以较新的 NAS 快照为准；
3. `boot.js` 启动时读取 `opencode.global.dat:rune.settings` / `settings.v3` / `layout` / `theme` 等，首帧即呈现用户主题；
4. 运行中每秒检查变化，并在 `pagehide`/visibilitychange 时用 fetch keepalive 补写；`PUT /__gateway/ui-settings`（管理员 + 同源校验 + 合并写入，带 `X-Fnos-Adapter: ui-sync`）保存回 NAS；
5. 本地为空/被清空时不覆盖非空 NAS 快照；离线本地修改标记 `dirty` 优先保留并稍后上传；
6. 2.5.1 旧快照只含裸 `settings.v3` 时，引导脚本先恢复旧键，上游 2.6.x 在打开时迁移出 `opencode.global.dat:settings.v3`，随后被同步桥捕获并合并回 NAS。

**同步范围（2.6.x 更新）**：
- 同步：裸 `settings.v*`（兼容迁移）、`opencode-color-scheme`、`opencode.global.dat:*` 中的 UI 偏好（`settings.v3`、`rune.settings`、`layout`、`theme`、`language`、`navigation.groups`、`sidebar.*`、`model`/`session.preferences` 等）。
- 排除：`opencode.global.dat:server`、`home.servers`、`prompt-history.v1`、`tips.queue`、`plugin.*`、`command.catalog.*`、`rune.launch.*`；以及所有 `opencode.settings:*`、`opencode.window.*`、`opencode.tabs.live.*`、IndexedDB 文档/草稿。
- 不迁移：按窗口/标签页的 `opencode.window.browser.<hash>.dat`（哈希含服务器 origin，换地址后自然不同；留待上游自身语义）。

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
- 升级/重装/配置保存均不重置已有端口；`install_callback` 重装时保留已有 `settings.env`；
- 2.6.x 升级不涉及静态 UI 目录更新；首次打开由上游自动迁移 UI 设置。

## 6. 数据与权限边界

| 路径 / 资源 | 用途 | 生命周期 |
| --- | --- | --- |
| `TRIM_PKGETC`（`/vol1/@appconf/opencode-fnos`） | 服务密码、`settings.env`（端口） | 卸载删除 |
| `TRIM_PKGVAR`（`/vol1/@appdata/opencode-fnos`） | SQLite/XDG、workspace、日志、备份、**settings 快照** | 卸载默认保留（可选删除） |
| `TRIM_PKGTMP` | 临时文件 | 可清理 |
| `TRIM_PKGHOME` | 应用用户 HOME | 卸载删除 |
| `/vol1/...` 用户目录 | 通过 fnOS「授权目录」由用户显式授权 | 应用不删除 |

安全边界：
- 应用进程以包用户运行（非 root）；仅 `opencode serve` 监听 `127.0.0.1`；网关仅监听 Unix Socket；
- 文件访问：fnOS 授权目录 + 系统 ACL；OpenCode 权限使用**原生 allow/ask/deny**（敏感操作由界面确认），应用不注入自定义权限规则；
- 模型配置：完全在应用内 OpenCode 设置中完成；Provider/API Key 由 OpenCode 原生存储（`PKGVAR` 内）；
- 设置快照：`PKGVAR/settings/ui-<uid>.json`（0600；仅管理员通过网关读写；排除 Provider 密钥/服务器连接/提示历史/窗口状态等）；
- 上游 UI：二进制内置、由 `opencode serve` 提供；包内不含 `server/ui` 静态文件；不声明 `data-share`、不创建软链、不开放公网端口。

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
│   ├── app/server/              # 构建输入：opencode（x86）与 opencode-arm（arm64）二进制（不入 git）；临时 staging 生成包内元数据
│   ├── ICON.PNG / ICON_256.PNG
│   └── LICENSE
├── packages/opencode-gateway/   # 零依赖 ESM 网关适配层（gateway-proxy.mjs 为唯一源码）
├── scripts/                     # fetch-upstream / build-fpk / verify-fpk / verify-upstream-integrity / dev-check / clean
├── sign-build/                  # sign.sh + 开发者证书 + 当前签名包（本地生成，不入 git；无签名输入缓存）
├── dist/                        # 当前 unsigned 包 + SHA256SUMS
├── docs/                        # 架构/安全/隐私/审核/状态/验证/设置同步
└── .github/                     # CI / Release 工作流 / 模板
```

## 8. 构建与发布流水线

![构建发布](diagrams/release-pipeline.png)

```mermaid
flowchart LR
  FETCH["fetch-upstream.sh 2.6.7 all<br/>官方归档 x64+arm64 校验"] --> BIN["x86/arm 二进制<br/>SHA256 e92f7128… / 1eeba81d…"]
  GW["packages/opencode-gateway/gateway-proxy.mjs"] --> ASM
  SKEL["apps/opencode-fnos 骨架"] --> ASM
  BIN --> ASM["组装 app/server<br/>（无静态 UI）"]
  ASM --> CHECK["stage-app（platform=x86/arm）<br/>+ UPSTREAM-INFO.json + 一致性门禁"]
  CHECK --> BUILD["fnpack build --nosign ×2"]
  BUILD --> UNSIGNED["dist/opencode-fnos-{x86,arm}-*-unsigned.fpk"]
  UNSIGNED --> SIGN["sign-build/sign.sh<br/>校验 SHA256 / i18n / 网关能力 → 证书导入 + build"]
  SIGN --> SIGNED["sign-build/*-signed.fpk"]
  SIGNED --> UPLOAD["开发者中心上传 → 解析 → 审核 → 发布上线"]
```

版本与基线：
- **应用/FPK 版本号基线段 = 上游 OpenCode 版本号**（当前 `2.6.7-2`，基线 `2.6.7`；纯上游同步用 `X.Y.Z`，适配层修复用 `X.Y.Z-N`，`dev-check.sh`/`verify-fpk.sh` 校验基线段）；开发者/发布者元数据指向 `anomalyco/opencode` 与 `lujih/fnos-opencode`；上游基线 `2.6.7` 按架构写入 `docs/upstream-baseline.json`，`server/BASELINE` 记录版本；
- 每次构建/签名校验二进制 SHA256 与基线一致；包内写入 `server/UPSTREAM-INFO.json`（fpkVersion=2.6.7）；
- `--nosign` 仅本地调试；上架必须开发者证书签名；
- 仓库只为每个架构保留一份上游二进制（x86 约 259 MiB、arm64 约 253 MiB），不为签名复制；`build-fpk.sh` 与 `sign.sh` 均通过 `stage-app.sh` 临时 staging（不再有 `sign-build/apps/` 缓存）。

## 9. 本机运行时自适应

`cmd/main`、`install_callback`、`upgrade_callback` 在 PATH 前部尝试加入：

```text
/var/apps/git/target/bin
/var/apps/python314/target/bin
/var/apps/python312/target/bin
```

存在则优先使用（Git 2.56 / Python 3.14 等），不存在回退系统命令（Git 2.39 / Python 3.11）。`manifest` 已声明必需的 `install_dep_apps=nodejs_v24`（网关运行时）；git/python 为可选增强。

## 10. 关键设计决策

1. **不 fork 上游**：上游是 Bun 单文件发行版；2.6.1 起 Web UI 由其内置提供，我们不再构建/修改 UI；2.6.3 原生支持同源凭据反向代理；2.6.4 起标准 async WebAssembly 扩大浏览器兼容；
2. **网关是纯适配层**：统一前缀反代 UI 与 API、鉴权/Basic 注入、管理员校验、设置同步桥、守护与恢复页；
3. **原生优先**：权限、模型/Provider 配置均使用 OpenCode 原生能力；适配层只补齐 fnOS 统一网关所需的同源会话凭据与设置持久化；
4. **设置同步桥**：不改上游文件，网关响应注入同源脚本 + NAS 按用户快照，解决 localStorage 按 origin 隔离问题；2.6.3 原生同源凭据取代旧凭据 shim；
5. **安全默认**：非 root、仅回环、统一网关、仅管理员；文件边界由 fnOS 授权目录 + ACL；无公网端口、无 data-share；
6. **可恢复**：启动清理残留子进程、端口被占自动切换、恢复页/健康检查、升级前备份 SQLite、日志轮转、进程组安全停止；
7. **可验证**：上游二进制 SHA256/版本、无 patch/上游源码副本、包内无静态 UI、无 `OPENCODE_UI_DIR` 依赖；
8. **明示上游要求**：Rune Web UI 2.6.4+ 使用标准 async WebAssembly，最低 Chrome/Edge 114+、Firefox 112+、Safari 17.4+（iOS 17.4+）；不再要求 JSPI。

## 11. 相关文档

- [STATUS.md](STATUS.md) · [UPSTREAM-INTEGRITY.md](UPSTREAM-INTEGRITY.md) · [ADAPTER-BOUNDARY.md](ADAPTER-BOUNDARY.md)
- [SETTINGS-PERSISTENCE.md](SETTINGS-PERSISTENCE.md) · [USER-GUIDE.md](USER-GUIDE.md)
- [SECURITY.md](SECURITY.md) · [PRIVACY.md](PRIVACY.md) · [AUTHORIZED-DIRECTORIES.md](AUTHORIZED-DIRECTORIES.md)
- [VALIDATION.md](VALIDATION.md) · [ADAPTER-REVIEW.md](ADAPTER-REVIEW.md) · [STORE-SUBMISSION.md](STORE-SUBMISSION.md)
