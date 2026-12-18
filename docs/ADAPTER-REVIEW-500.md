# 适配层审查报告（500 字内，498 字，v2.1.0 / OpenCode 2.6.3）

【范围】飞牛适配层与2.6.3 UI反代/设置同步/分架构打包；上游未改。
【一致性】2.6.3 x86(ad17f724…)、arm64(66fcf3d8…)与官方归档一致；无源码/DB/patch、无server/ui；两项：运行时配置(update:disable+session_asset)、HTML响应注入设置同步脚本(X-Fnos-Adapter校验头)。
【适配】网关反代Rune UI/API/WS/SSE；设置保存接受Sec-Fetch-Site/X-Fnos-Adapter/Origin-Referer；2.6.3原生同源凭据，移除旧fetch shim；修复Rune越界panic。
【分架构】stage-app按x86/arm；build/sign/verify/CI双架构；x86/arm包130,752,692/129,916,388B；arm仅哈希/ELF/FPK校验。
【验证】2.6.3模拟fnOS网关+Chromium160：99请求带Cookie、0失败；双origin设置同步一致；会话资产200。
【结论】通过，可提交；UI需JSPI；ARM待真机。
