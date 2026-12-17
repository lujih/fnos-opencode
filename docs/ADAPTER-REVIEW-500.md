# 适配层审查报告（500 字内，509 字，v2.0.1 / OpenCode 2.6.1）

【范围】飞牛适配层与2.6.1 UI反代/设置同步桥；上游未改。
【一致性】二进制25c545e4…与官方归档90802c57…一致；无源码/DB/patch、无server/ui；两项例外：禁用自更新、HTML响应注入脚本（设置同步+同源凭据shim）。
【适配】网关反代Rune UI/API/WS/SSE；无尾斜杠308；HTML注入兼容无head；资源透传压缩、HTML/API用identity；2.0.1 shim仅对同源fetch强制same-origin（跨源不变），修复fnOS下API 401/“无法连接”。
【设置同步】同步opencode.global.dat:*、opencode-color-scheme、旧裸settings.v3迁移；排除server/历史/窗口/tabs.live/IndexedDB；实测换origin/清缓存恢复、迁移回写。
【验证】包130,532,941B；dev-check/一致性/FPK通过；Chromium160+模拟fnOS网关：修复前API401，修复后UI/API200/WS带Cookie。
【结论】审查通过，可签名提交；UI需JSPI浏览器。
