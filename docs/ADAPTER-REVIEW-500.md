# 适配层审查报告（500 字内，500 字，v2.2.0 / OpenCode 2.6.5）

【范围】飞牛适配层与2.6.5 UI反代/设置同步/分架构；上游未改。
【一致性】2.6.5 x86(e28957f7…)、arm64(c8781f96…)与官方归档一致；无源码/DB/patch、无server/ui；两项：运行时配置(update:disable+session_asset)、HTML注入同步脚本(X-Fnos-Adapter头)。
【适配】网关反代Rune UI/API/WS/SSE；设置保存接受Sec-Fetch-Site/X-Fnos-Adapter/Referer；2.6.3+原生同源凭据，旧shim移除；2.6.4+免JSPI（Chrome114+/FF112+/Safari17.4+）；修复同源反代会话过期。
【构建】stage-app按x86/arm；build/sign/verify/CI双架构；x86/arm包132,175,736/131,332,832B；arm仅哈希/ELF/FPK。
【验证】2.6.5模拟fnOS网关+Chromium160：237请求带Cookie；双origin同步一致；会话资产200。
【结论】通过可签；ARM待真机。
