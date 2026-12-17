# 适配层审查报告（500 字内，487 字，v2.0.0 / OpenCode 2.6.1）

【范围】飞牛适配层（网关/生命周期/打包）与 2.6.1 设置同步桥；上游代码/二进制/内置UI未改。
【一致性】二进制 SHA 25c545e4… 与官方归档一致（归档 90802c57…）；无源码/DB/patch；包内无 server/ui；两项例外：禁用自更新、HTML响应注入同步脚本。
【适配】网关反代上游 Rune UI 与 API/WS/SSE；无尾斜杠308；HTML注入兼容无head页面；资源透传压缩，HTML/API用identity；管理员/同源校验延续。
【设置同步】同步 opencode.global.dat:*、opencode-color-scheme、旧裸 settings.v3（迁移）；排除 server/历史/窗口/tabs.live/IndexedDB；实测换origin恢复主题、清缓存、旧设置迁移回写。
【验证】包130,530,480B；dev-check/一致性/FPK校验通过；Chromium160经网关加载无错误；无管理员403、跨站403。
【结论】审查通过，上游一致，可签名提交；上游UI需JSPI现代浏览器。
