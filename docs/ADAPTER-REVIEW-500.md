# 适配层审查报告（500 字内，499 字，v2.0.2 / OpenCode 2.6.1）

【范围】飞牛适配层与2.6.1 UI反代/设置同步桥；上游未改。
【一致性】二进制25c545e4…与归档90802c57…一致；无源码/DB/patch、无server/ui；例外两项：禁用自更新、HTML响应注入脚本（凭据shim、设置同步）。
【适配】网关反代Rune UI/API/WS/SSE；无尾斜杠308；HTML注入兼容无head；资源透传压缩、HTML/API identity。2.0.2修复fnOS网关改写Host致设置保存误拒：接受Sec-Fetch-Site=same-origin、X-Fnos-Adapter头、Origin/Referer同源；跨站/同站异源拒绝并记日志；新快照覆盖旧dirty。
【同步】同步opencode.global.dat:*、opencode-color-scheme、旧settings.v3迁移；排除server/历史/窗口/tabs.live/IndexedDB。
【验证】包130,538,239B；fnOS网关+Chromium160：A改→B恢复；跨站403；旧dirty被新快照覆盖。
【结论】通过，可提交；UI需JSPI。
