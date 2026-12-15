# AI开发治理局 v1.1.0 · 独立质量治理 | Public Beta

你要求“关闭程序再打开，笔记还在”。如果只证明点击保存后能看到文字，交付还缺一次真正的重启读回。

- **先约定，再检查**。关键任务派发前从用户批准的原文列出验收条件。司策令独立检查这一次交付，记录每项实际结果和能推翻结论的反例。
- **核对原始输出**。精确文本可自动比对。漏项、重复项、交付版本不符、返工前的交接记录和未解决的反例都会阻止逐项验收通过。
- **保留人的判断**。专业判断要说明理由，用户验收要核对原始反馈。脚本无法替人判断质量或认证真实身份、授权与平台通信。
- **旧项目继续使用原记录**。简单任务保留短流程。已有项目不用迁移历史。新检查仅对派发时启用 PER_CRITERION 的任务生效。

## 安装与使用

复制这一句给 Codex。

```text
请从 https://github.com/nf2huochao/AI-Dev-Governance 的 v1.1.0 标签安装 AI开发治理局（AIDG），用仓库的 scripts/install-local-skill.ps1 安装运行文件。先检查 AIDG 和旧名 ai-dev-governance，已有版本就停下告诉我来源和备份方案，不要覆盖或迁移项目。完成后告诉我如何在新对话调用。
```

在新对话输入 `$AIDG`。可直接说“按我确认的要求逐项验收，告诉我哪些有实测、哪些还没验证”。通用小写命名校验器不接受大写名称，客户端识别情况可能不同。

[首次使用](../docs/FIRST-USE-ONBOARDING.zh-CN.md) · [验收规则](../protocols/review-protocol.md) · [问题反馈](https://github.com/nf2huochao/AI-Dev-Governance/issues)

## English

For critical tasks, the planner records the agreed criteria before dispatch and checks each one against the latest handoff, build and raw evidence. A successful save in memory cannot prove persistence after reopening. The exact-text check compares expected, observed and recorded output. Judgment calls require reasons and user acceptance requires a feedback reference. These checks cannot authenticate real users, communication or reviewer independence. Existing history and lightweight tasks stay on their original path.

```text
Install AI Dev Governance (AIDG) from tag v1.1.0 at https://github.com/nf2huochao/AI-Dev-Governance using scripts/install-local-skill.ps1. Check for both AIDG and the old name ai-dev-governance. If found, stop and explain its location and backup options. Do not overwrite it or migrate any projects. Tell me how to invoke it in a new chat.
```

Start a new chat and invoke `$AIDG`. This is a public beta. Platform discovery may vary. The generic lowercase-only Skill validator rejects the uppercase invocation name.
