## 变更说明

- 变更类型：<!-- 新功能 / 行为修复 / 安全或依赖 / 构建发布 / 文档或格式 -->
- 关联 Issue：<!-- 例如 Fixes #12；没有则说明背景 -->
- 影响范围：<!-- 网关 / 生命周期 / 设置同步 / 打包签名 / 文档 -->

## 上游一致性（绝对守则）

- [ ] 未修改 OpenCode 上游源码/二进制/数据库/UI 文件（`index.html`、`_assets` 等）
- [ ] 未新增任何 patch；仓库内无上游源码副本
- [ ] 如涉及新的打包/适配例外，已更新 `docs/UPSTREAM-INTEGRITY.md` 并说明理由
- [ ] 未提交私钥、API Key、个人目录/会话数据或含隐私的截图

## 验证

- [ ] `./scripts/dev-check.sh` 通过
- [ ] `node --check packages/opencode-gateway/gateway-proxy.mjs` 通过
- [ ] 如涉及构建/签名：`./scripts/build-fpk.sh` 与 `./scripts/verify-fpk.sh` 通过，并附产物 SHA256
- [ ] 如涉及行为变更：已更新 `docs/VALIDATION.md` 或说明验证方式
- [ ] 如涉及真机行为（升级/设置同步/终端/授权目录/应用中心）：已注明真机验收状态；未验收时明确标记为“待真机验收”

## 文档

- [ ] 已更新相关文档（README / docs / CHANGELOG / 审核材料等）
- [ ] 文档链接检查通过（`dev-check.sh` 包含）
- [ ] 若涉及发版：已更新 `manifest` 版本、i18n changelog、`CHANGELOG.md`

## 备注

<!-- 未完成项、环境限制、失败日志或后续任务；不要粘贴敏感信息 -->
