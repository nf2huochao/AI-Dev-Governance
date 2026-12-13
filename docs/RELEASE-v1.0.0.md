# AI开发治理局 v1.0.0 · Public Beta

[中文介绍](../README.md) · [English overview](../README.en.md) · [更新记录](../CHANGELOG.md)

## 从一句需求到一次有依据的验收

看见保存按钮后，还得检查软件关掉再打开时笔记是否还在。v1.0.0 将同一个用户目标带到任务、交接和验收里。缺少约定的证据时，团队可以返工、记录阻断或请求决定。

- **先把想法说清楚。** 内置提示词先行者。只要提示词时无需团队，一次问一个关键问题，支持跳过、代选、直接生成和局部修改。
- **需求变化后少做重复工作。** 项目记忆区分事实、决定、假设和待定项。原始依据失效后，沿已登记的依赖查找受影响的任务，保留历史，复核后再继续使用。
- **对照实际结果验收。** 对已关联用户目标的任务，检查派发要求、最近一次交接、评审结论和证据路径。空白验收条件不能误读为下一行的内容。
- **减少误开工。** 规划提示词中的批准示例、冲突状态和生成提示词的确认都不能用来授权开发。

## 调用方式

在 Codex 输入 `$AIDG`（全大写），技能列表显示 **AI开发治理局**。旧版安装名为 `ai-dev-governance`，安装时会同时检查新旧名称。通用 Agent Skills 规范要求小写，严格执行该规范的工具可能拒绝大写名称。

## 安装与升级

[下载运行包](https://github.com/nf2huochao/AI-Dev-Governance/releases/download/v1.0.0/ai-dev-governance-v1.0.0.zip)，或在 Codex 发送下方指令。

```text
请从 https://github.com/nf2huochao/AI-Dev-Governance 的 v1.0.0 标签安装 AI开发治理局（AIDG），用仓库的 scripts/install-local-skill.ps1 安装运行文件。先检查 AIDG 和旧名 ai-dev-governance，已有版本就停下告诉我来源和备份方案，不要覆盖或迁移项目。完成后告诉我如何在新对话调用。
```

旧项目不会自动迁移。请保留已有角色、批准和日志，在任务交接结束后核对规则。升级前把旧安装备份到技能扫描目录之外。

## English

Type `$AIDG` in uppercase. The skill picker label is **AI开发治理局**. The installer checks both AIDG and the previous name, ai-dev-governance. Tools that enforce lowercase Agent Skills names may reject this Codex-specific spelling.

Prompt Pioneer can produce a standalone prompt without creating a project. Team mode reuses confirmed answers and links the agreed result to dispatch, handoff and review. Project memory records sources and revisions so a changed rule can flag work that depends on it. Untracked older work needs manual inspection. The approval checks distinguish examples from actual summary markers, and a blank criterion can no longer consume the next line.

```text
Install AI Dev Governance (AIDG) from tag v1.0.0 at https://github.com/nf2huochao/AI-Dev-Governance using scripts/install-local-skill.ps1. Check for both AIDG and the old name ai-dev-governance. If found, stop and explain its location and backup options. Do not overwrite it or migrate any projects. Tell me how to invoke it in a new chat.
```

Back up any previous installation outside the discovery directories. Existing teams retain their own policies and history. Compare versions at a task boundary before migrating.

## 验证范围 · Validation scope

本版保留公开测试标记。脚本可以检查文件、引用和状态转换。真实通信、回唤、外参师访问和使用者实际验收必须另行核实。

This release remains a public beta. Local checks cover records, references and transitions. Verify real messaging, wakeups, advisor access and user acceptance separately in the target environment.
