# 适配层审查报告（500 字内，444 字，v2.6.5-1 / OpenCode 2.6.5）

> **历史文档（已过时）**：记录 2.6.5 时期的审查/修复过程，仅供追溯；当前状态见 [STATUS.md](STATUS.md) 与 [VALIDATION.md](VALIDATION.md) §18。

【范围】飞牛适配层2.6.5-1（基于OpenCode 2.6.5）；上游未改。
【一致性】2.6.5 x86(e28957f7…)、arm64(c8781f96…)与官方归档一致；无源码/DB/patch、无server/ui；两项：运行时配置(update:disable+session_asset)、HTML注入同步脚本(X-Fnos-Adapter头)。
【修复】网关同源/CSRF与WS校验、Referer伪造、并发重启、PID/启动清理；卸载设置快照；路径段/重复头/Cookie/转发头；日志轮转；设置并发；HTML超时；许可证入包；13项集成测试。
【构建】x86/arm双架构2.6.5-1 unsigned包；ARM仅哈希/ELF/FPK校验（无ARM真机）。
【验证】网关13项测试通过；2.6.5真实UI经模拟fnOS网关/Chromium：447请求全部带Cookie、0失败；双origin设置同步一致；会话资产200。
【结论】通过，可签名；ARM待真机。
