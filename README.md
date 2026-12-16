[**English**](README.en.md)　·　简体中文　·　安装后输入 `$AIDG`

# AI开发治理局 · AI Dev Governance

**不懂代码，怎么知道 AI 做出来的软件，真的符合你的要求？**

AI开发治理局是一款装在 Codex 里的开源 Skill，帮你监督 AI 开发软件。你用自己的话说清楚想解决什么问题，它会和你一起定下**怎么试、看到什么结果才算做好**。

开工后，你能看到三个独立的 AI 对话，随时可以插话纠偏。一个盯住目标，一个写代码，另一个按约定检查成果。没做对就退回修改，没法验证就告诉你还差什么。**你不用读代码，也能知道哪些功能可以试用、哪些还没做完、哪些事需要你拍板。**

![山水工坊中的四位协作者，从左至右分别负责方向、规划、实现和独立观察](docs/images/v1/atelier.webp)

[**v1.1.0 公开测试版**](https://github.com/nf2huochao/AI-DG/releases/tag/v1.1.0)　·　[下载运行包](https://github.com/nf2huochao/AI-DG/releases/download/v1.1.0/ai-dev-governance-v1.1.0.zip)　·　[首次使用](docs/FIRST-USE-ONBOARDING.zh-CN.md)　·　[更新记录](CHANGELOG.md)　·　[反馈问题](https://github.com/nf2huochao/AI-DG/issues)　·　[Apache-2.0](LICENSE)

## 你负责做决定，AI 负责把结果验证清楚

| 你关心的事 | 治理局帮你做什么 |
| --- | --- |
| 我只有一个想法，不知道怎么提需求 | 内置的提示词先行者（PP）一次问一个关键问题，帮你理清要做什么、哪些先不做、最后怎么验收 |
| AI 说测试通过了，我还要看什么 | 负责验收的对话核对实际操作、结果和失败记录，告诉你哪些已经验证，哪些还需要亲自试 |
| 做了几天，怎么跟最初说的不一样了 | 对照你批准的目标和历次改动，指出偏差。你可以随时叫停或纠正方向 |
| 我不在电脑前，遇到审批怎么办 | 把需要你决定的事情单独列出来。只要还有已授权、互不影响的工作，就先做那些 |
| 换个对话，要从头解释吗 | 从项目记录找回之前的决定和上次交接的位置。记录有冲突时先核实，再接着做 |

### 一条能亲手验证的要求长什么样？

“加个保存按钮”说清了要做的功能。**“写完笔记，点保存，关掉软件再打开，刚写的内容还在”**，才说清了你要的结果。

如果只看到了按钮，验收就还没结束。负责检查的对话要核对重新打开后的内容。要是当前环境打不开软件，它应该把这一步列为“未验证”，并告诉你怎么试。

**v1.1.0 新增[逐项验收](protocols/review-protocol.md)**。你可以直接问：“重新打开后，实际读到了什么？”关键任务派发前，司策令先记下预期结果，验收时再核对这次交付的原始输出。缺了一项、拿错版本、约定的文字对不上，都不能通过。用起来顺不顺手，仍由你判断。

## 安装和第一次使用

本版主要在 Windows 上验证。完整团队需要 Codex 支持独立可见的对话、可核实的身份、相互发消息和回唤。只写提示词无需这些团队能力。外参师及 MCP 均可选。

### 1. 复制一句话给 Codex 安装

```text
请从 https://github.com/nf2huochao/AI-DG 的 v1.1.0 标签安装 AI开发治理局（AIDG），用仓库的 scripts/install-local-skill.ps1 安装运行文件。先检查 AIDG 和旧名 ai-dev-governance，已有版本就停下告诉我来源和备份方案，不要覆盖或迁移项目。完成后告诉我如何在新对话调用。
```

安装完成后，在新 Codex 对话输入 **`$AIDG`**（全大写），选择 **AI开发治理局**。如果找不到，重启 Codex，再检查是否有同名旧版。已有项目请在任务交接结束后核对规则差异，安装新版不会自动升级正在运行的团队。

<details>
<summary>也可以用 Windows PowerShell 手动安装（需要 Git）</summary>

```powershell
$src = Join-Path $env:TEMP ("ai-dev-governance-" + [guid]::NewGuid())
git clone --depth 1 --branch v1.1.0 https://github.com/nf2huochao/AI-DG.git $src
if ($LASTEXITCODE -ne 0) { throw "GitHub download failed" }
powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $src "scripts\install-local-skill.ps1")
```

默认安装在当前用户主目录下的 `.agents/skills/AIDG`。安装器只复制运行清单里的文件，检测到同名安装会停止。没有 Git 时，下载上方运行包，解压后按[首次使用指南](docs/FIRST-USE-ONBOARDING.zh-CN.md)安装。

</details>

### 2. 选一种开始方式

**想法还不成熟，先拿一份提示词。** 在新对话里发送下面这句话。

```text
$AIDG 我想做一个随手记东西的小工具。先帮我把想法整理成一份能交给新对话的提示词，先不开发。
```

PP 先看你已有的材料，只问最影响结果的一件事。你可以说“跳过”“你决定”“只修改保存方式”或“直接生成”。信息充分时，它会简短确认理解，随后给你一份能独立使用的提示词。直接生成会跳过确认。交付文本后即停，不建团队，也不自动执行其中的任务。

**已经知道要做什么，直接建团队。** 在自己的独立项目文件夹打开 Codex，发送下面这句话。

```text
$AIDG 用默认角色名建立团队。做一个本地笔记工具。输入文字点保存，关掉软件再打开，内容还在。只用测试笔记，不上传数据。先核实团队通信，再给我看项目启动摘要。
```

### 3. 确认边界，再决定开工

当前对话保留为唯一天枢核。确认工作区、角色名和授权范围后，只新增司策令和执造者。团队先核实两组真实收发与回唤，再整理《项目启动摘要》。已有答案会沿用。你也可以到外部对话讨论，再把批准的摘要带回来一次。

确认目标、排除项和验收方法后，你可以说“批准这版摘要，在约定范围内开工”。确认生成提示词、批准需求、授权执行是三件事。你可以一次说清，不必逐个角色重复批准。

## 四个角色怎样接力

![天枢核向司策令交代目标，司策令派发给执造者，交接后逐级报告。外参师按需独立审查](docs/images/v1/relay-zh.svg)

| 角色 | 负责什么 | 有问题时可以这样问 |
| --- | --- | --- |
| [天枢核](roles/core-architect.md) · Core Architect | 管方向、阶段和架构，处理偏离与升级 | “现在做的功能，还在我批准的第一版范围里吗？” |
| [司策令](roles/mission-planner.md) · Mission Planner | 拆任务，先写明验收条件，再独立审查交付 | “关掉软件再打开，笔记还在吗？哪一条还没验证？” |
| [执造者](roles/build-executor.md) · Build Executor | 承担业务代码修改，提交改动、测试和失败证据 | “把笔记丢失的复现步骤交给司策令。” |
| [外参师](roles/external-advisor.md) · External Advisor | 在重大分歧、反复返工或关键阶段独立看原件 | “还有什么证据能推翻当前结论？” |

你掌握重要方向和高风险决定。日常只有执造者改业务代码，不能自己给自己判通过。外参师不参与普通派单。可以选用具备可核实只读权限的 Claude Code、Gemini CLI，或通过 MCP 连接独立顾问。第三方工具可能把内容发送给服务提供方，接入前请核对可共享范围。详见[外参师接入指南](docs/MCP-EXTERNAL-ADVISOR-SETUP.zh-CN.md)。

### 一项工作交审时，其他人能继续做吗？

**主分支预览，尚未包含在 v1.1.0 安装包中。** 例如，导入功能交审后，空闲的执行者可以先处理互不依赖的导出功能。导入需要返修时，优先交回原作者。司策令分批检查，主执造者统一合并和复测。

[持续并行开发](protocols/rolling-work.md)默认关闭。你可以只授权一次，也可以明确允许本项目跨任务复用，并指定人数上限、模型和推理档。没有独立工作就不增派。实际派发与唤醒取决于平台能力。

### 一次任务怎么结束

司策令说清范围、验收证据和停止条件，执造者确认接收后独立开发，交回改动和实测结果。司策令查看证据，决定**通过、返工、阻断或升级**。当前目标完成就报告天枢核，由它检查阶段要求。单个任务通过不代表整个项目可交付。

发送方交接后让出执行权，等真实消息或调度事件唤醒。定时巡检需要平台调度支持。客户端停止运行、无法回唤、额度用完或没有可独立推进的任务时，工作会暂停。

## 需求变了，哪些结果要重新检查？

![从手动保存改为自动保存时，需要重查关闭再打开后能否找回笔记，字体设置可以继续做](docs/images/v1/memory-zh.svg)

后来你说“我不想每次都点保存，写完直接关掉也要能找回来”。原来那次测试只证明点过保存后能找回内容。新要求下，还得试一次**不点保存直接关闭**。旧测试结果会保留，和保存方式无关的工作可以继续。

项目记忆会记录决定的来源、变更原因和相关任务。依据变了，团队可以找出需要复查的工作。没有登记关联的旧任务仍需补查。经验要经过独立复核和你的确认，才会在当前项目复用。

你可以问“上次为什么这样决定，改了会影响哪些功能？”也可以说“先别用这条经验”。团队会核对原始记录，区分临时暂停和长期停用。验收文件后来被替换时，团队需要先核实旧版。未登记的历史仍需人工核对。

| 碰到的情况 | 接下来会发生什么 |
| --- | --- |
| 等你批准真实数据接入 | 挂起相关任务，记入《等你回来批》。同一目标下还有已授权、无依赖且不抢写文件的工作，就先做那些 |
| 隔了几天回到项目 | 说“读取已有记录，从上次交接继续”。核对身份、批准、进度和证据，避免重新建队 |
| 对话记录和项目快照不一致 | 保留两边依据，核实最后一次真实交接，不猜测应该重做哪个任务 |
| 只想改一处 | 说“只改这一项，列出会受影响的结果”。其他决定继续沿用 |

<details>
<summary>想看内部依据？展开查看项目记录和技术协议</summary>

项目的 `.ai-governance/` 保存工作记录。启动摘要写目标，`CURRENT_MISSION.md` 写当前范围和终点，`PROJECT-MEMORY.jsonl` 记录有来源的依据，`RELAY_EVENTS.jsonl` 留存交接历史，`PENDING-HUMAN-APPROVALS.md` 列出待决定事项。请勿公开上传这些项目私有文件。

[先建团队再规划](references/BOOTSTRAP-RUNBOOK.md)（`TEAM_FIRST_BOOTSTRAP`） · [PP 原文](references/PROMPT-PIONEER.md) · [项目记忆](protocols/project-memory.md) · [接力](protocols/relay-protocol.md) · [验收](protocols/review-protocol.md) · [巡检](protocols/watchdog.md) · [异常升级](protocols/escalation-protocol.md)

</details>

## 能力边界与常见问题

**只有一个对话能用，怎么办？** 可以先使用 PP。团队能力不足时会报告 `CAPABILITY GAP`，普通子代理、日志或发送成功都不能代替真实对话的收发与执行。安装 Skill 本身不会给客户端增加通信工具。

**哪些事仍要我批准？** 生产操作、真实业务数据写入、使用真实凭据、付费、不可逆操作、公开发布或改变冻结架构都需明确批准。治理规则无法替代工具本身的权限隔离。

**通过测试意味着什么？** 本版仍在收集外部使用反馈（`EXTERNAL_VALIDATION_IN_PROGRESS`）。脚本能核对结构、引用和状态变化。真实跨对话回唤、外部连接、用户授权和业务效果必须分别核实。见[实测清单](docs/REAL-BEHAVIOR-VALIDATION.md)和[故障恢复指南](docs/FAILURE-RECOVERY.zh-CN.md)。

## 历史版本

| 版本 | 主要变化 |
| --- | --- |
| [v1.1.0](https://github.com/nf2huochao/AI-DG/releases/tag/v1.1.0) | 独立质量治理，逐项核对交付版本、原始结果与反例 |
| [v1.0.1](https://github.com/nf2huochao/AI-DG/releases/tag/v1.0.1) | 按依据逐项复核、验收文件变更检测、历史身份恢复和记忆追溯 |
| [v1.0.0](https://github.com/nf2huochao/AI-DG/releases/tag/v1.0.0) | 内置 PP、项目记忆、变更追溯和按用户结果验收 |
| [v0.1.7](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.7) | 外参师改为可选，待批任务可以挂起 |
| [v0.1.6](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.6) | 修复恢复误判，核对任务快照和安装来源 |
| [v0.1.5](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.5) | 检查交接后的轮询，核对外参师连接目标 |
| [v0.1.4](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.4) | 写入前校验，区分实现、测试、真实接通和用户验收 |
| [v0.1.3](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.3) | 核对线程身份、交付证据和任务结束条件 |
| [v0.1.2](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.2) | 修复角色创建重试和历史记录恢复 |
| [v0.1.1](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.1) | 改进首次引导、安装和证据说明 |
| [v0.1.0](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.0) | 首个公开测试系列，建立四角色接力规则 |
| [v0.1.0-beta.1](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.0-beta.1) | 最初的公开测试包 |

[完整更新记录](CHANGELOG.md) · [版本发布页](https://github.com/nf2huochao/AI-DG/releases) · [提交使用反馈](https://github.com/nf2huochao/AI-DG/issues/new/choose)

反馈时请提供版本、复现步骤和脱敏截图。请勿上传凭据、客户资料、私有源码、聊天原文或完整日志。
