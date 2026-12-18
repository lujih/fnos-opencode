# 适配层审查报告（500 字内，496 字，v2.0.3 / OpenCode 2.6.1）

【范围】飞牛适配层与2.6.1 UI反代/设置同步/会话资产配置；上游未改。
【一致性】二进制25c545e4…与归档90802c57…一致；无源码/DB/patch、无server/ui；两项：上游运行时配置（禁用自更新+session_asset，2.0.3供会话媒体）、HTML响应注入脚本（同源凭据+设置同步/CSRF）。
【适配】网关反代Rune UI/API/WS/SSE；无尾斜杠308；HTML注入兼容无head；资源透传压缩；设置保存CSRF接受Sec-Fetch-Site/X-Fnos-Adapter/Origin-Referer；新NAS快照覆盖旧dirty；启用session_asset使会话资产API由503→200，修复Media面板。
【同步】同步opencode.global.dat:*等UI偏好；排除server/历史/窗口/tabs.live/IndexedDB。
【验证】包130,538,891B；门禁通过；模拟fnOS网关：A改→B恢复；跨站403；旧dirty被新快照覆盖；会话资产API经网关200。
【结论】通过，可提交；UI需JSPI。
