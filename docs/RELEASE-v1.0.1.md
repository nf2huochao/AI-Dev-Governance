# AI开发治理局 v1.0.1 · 事实治理与项目记忆 | Public Beta

[中文介绍](../README.md) · [English overview](../README.en.md) · [更新记录](../CHANGELOG.md)

## 需求改了，之前的结果还能用吗？

只要告诉团队“这条改了，帮我查查影响”。团队会核对旧决定的来源、哪些任务用了它、哪些结果需要重验。已确认的其他要求继续保留。没有登记过的历史仍要查原件。

- **查依据。** 直接问“当时为什么这么决定？”团队可沿项目记录核对来源、批准、复核和关联任务。
- **纠正和停用。** “这次先不用”和“以后停用”分开处理。历史保留，停用不会删除原件。记录失败经验时可以写明何时值得重试。
- **逐项复核。** 修过其中一个输入，不能自动消除其他输入后来发生的变化。已结项后出现的新问题交给天枢核评估。
- **核对验收原件。** 新派单、交接、评审和关键结果自动记录文件指纹。明确否决后不能直接换一份文件通过。
- **换对话后保留历史。** 依据换绑前后的实际身份分别校验。新接力须重新核实真实通信。

## 安装与升级

[下载运行包](https://github.com/nf2huochao/AI-Dev-Governance/releases/download/v1.0.1/ai-dev-governance-v1.0.1.zip)，或把以下内容复制给 Codex。

```text
请从 https://github.com/nf2huochao/AI-Dev-Governance 的 v1.0.1 标签安装 AI开发治理局（AIDG），用仓库的 scripts/install-local-skill.ps1 安装运行文件。先检查 AIDG 和旧名 ai-dev-governance，已有版本就停下告诉我来源和备份方案，不要覆盖或迁移项目。完成后告诉我如何在新对话调用。
```

在新对话中输入 `$AIDG`。找不到时重启 Codex。已有项目先在任务边界对照版本和备份，不自动迁移、不回填旧指纹。对缺少复核范围的旧记录需回到原始证据。大写命令可能不兼容严格要求小写名称的工具。

## English

Trace decisions to their sources, stop using a withdrawn lesson and record when a failed approach is worth retrying. Rechecks now track the specific inputs they cover. The writer fingerprints new contracts, handoffs, reviews and final evidence. Recovery distinguishes historical bindings from current targets. Old records are preserved without inventing verification.

```text
Install AI Dev Governance (AIDG) from tag v1.0.1 at https://github.com/nf2huochao/AI-Dev-Governance using scripts/install-local-skill.ps1. Check for both AIDG and ai-dev-governance. If either exists, stop and explain backup options. Do not overwrite installations or migrate projects.
```

Invoke `$AIDG` in a new Codex chat. Restart Codex if needed. Strict lowercase-only tools may reject this name.

## 验证范围 · Validation scope

公开测试版。本地校验覆盖记录、版本和流程。实际跨对话唤醒、外部连接、独立审查者身份、用户批准与最终效果须另行核实。

Public beta. Verify real messaging, wakeups, reviewer identity, external access, authorization and outcomes separately.
