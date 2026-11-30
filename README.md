[English](README.en.md) | **简体中文**

# AI 开发治理局 / AI Dev Governance

**给 Codex 组一个看得见、随时能插话、离开电脑也不停工的三人开发班子。**

**核心原则：No AI supervises itself. / AI 无法自我监督。**

<p align="center">
  <img src="docs/images/four-roles-banner.png" alt="AI 开发治理局四角色协作全景" width="100%">
</p>

## 解决哪三个真实痛点？

如果你已经在用 Codex 连续开发完整项目，你大概率遇到过这三个问题：

1. **单对话写着写着就跑偏，还会自己验收自己**：同一个 AI 既定方案、又写代码、又跑测试、又宣布“已完成”，往往漏掉关键问题。
2. **隐藏子代理是黑盒，没法随时插话纠偏**：子代理藏在后台，中间怎么想的看不到，跑偏了也没法点进去直接沟通。
3. **人一离开电脑，开发就卡死干等**：AI 动不动停下来问一句“允许跑测试吗”，或者遇到一个待确认的小决定就把整个项目卡住不动。

**AI 开发治理局的做法**：
- **三个看得见的独立对话接力干活**：**天枢核（Core Architect）**把握全局方向，**司策令（Mission Planner）**拆任务并独立验收，**执造者（Build Executor）**专心写代码和测试。每个角色都在独立窗口里，历史可查、随时可插话。
- **挂起不卡死（Park & Pivot）**：开机一次性约定免打扰安全边界（跑测试、改代码、本地提交默认放行）；真遇到需要你拍板的高风险决定，自动记入 `.ai-governance/PENDING-HUMAN-APPROVALS.md`（《等你回来批》清单）并挂起当前任务，立刻切去推进其他无依赖任务，等你回来集中审批。
- **可选跨工具外部审查，不再强制配 MCP**：V0.1.7 取消了“必须先配通 ChatGPT MCP 才能开工”的硬门槛。三对话真实通信经核验、用户批准启动摘要后即可开始开发；需要第二视角把关时，可选用本机 **Claude Code CLI / Gemini CLI** 在已核实的只读权限下审查 `git diff`（无需 MCP），也可按需接入 MCP 顾问。

---

<a id="installation"></a>

## 3 步快速开始（当前版本：`v0.1.7`）

> 当前公开测试版为 v0.1.7。重新安装 Skill 不会自动迁移现有项目的治理规则；更新前先在任务边界核对版本差异。

> **适用环境**：面向已在 Windows + Git + Codex 环境下连续开发项目的独立开发者与小团队（要求 Codex 具备跨对话创建与消息回唤能力）。

### 第 1 步：让 Codex 帮你安装（推荐）

把下面这句话复制给 Codex：

```text
请从 https://github.com/nf2huochao/AI-Dev-Governance 的 v0.1.7 版本安装 AI Dev Governance Skill；先检查是否已有同名安装，有则先说明安全备份或更新方法，未经我确认不要覆盖。安装后请在新对话检查 Skill 是否被发现；已有项目先只读检查规则版本，不重建团队、不改写历史。
```

<details>
<summary>或者使用 Windows PowerShell 手动安装</summary>

```powershell
$src = Join-Path $env:TEMP ("ai-dev-governance-" + [guid]::NewGuid())
git clone --depth 1 --branch v0.1.7 https://github.com/nf2huochao/AI-Dev-Governance.git $src
if ($LASTEXITCODE -ne 0) { throw 'GitHub 下载失败，安装未执行' }
powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $src "scripts\install-local-skill.ps1")
```

</details>

### 第 2 步：在你的项目目录新建对话并建立三人班子

重启或打开 Codex，选中你要开发的独立项目文件夹，新建对话发送：

```text
$ai-dev-governance 帮我建立这个项目的治理团队：使用默认角色名；在我批准的项目和任务范围内改代码、跑测试、构建和本地 git commit 可连续执行；涉及生产环境、真实业务数据写入、真实凭据、付费、不可逆操作、公开发布或冻结架构变更时，记到待审批清单里挂起，先做其他不依赖的任务。
```

### 第 3 步：确认项目目标，直接接力开工

当前对话自动成为唯一 **天枢核**，并另外建立 **司策令** 与 **执造者** 两个可见对话完成通信核验。确认项目目标与第一版范围后，团队立即进入 `Mission → TASK → HANDOFF → Review` 自动接力开发。

详细操作见：[首次使用指南](docs/FIRST-USE-ONBOARDING.zh-CN.md) · [外参师可选审查指南](docs/MCP-EXTERNAL-ADVISOR-SETUP.zh-CN.md) · [中断与恢复指南](docs/FAILURE-RECOVERY.zh-CN.md)

---

## 四个角色如何协同

```text
                    用户 / Human Governor
                            │
                目标确认 · 安全边界 · 集中审批
                            │
              ┌─────────────┴─────────────┐
              │                           │
       外参师 External Advisor        天枢核 Core Architect
       (可选) 跨工具只读审查/MCP         方向 · Phase · Mission · Gate
                                          │
                                          ▼
                                 司策令 Mission Planner
                                 拆任务 · 派发 · 独立验收 · 挂起切线
                                          │
                                          ▼
                                 执造者 Build Executor
                                 编码 · 测试 · Commit · Handoff
                                          │
                                          └──────► 回到司策令验收
```

- **天枢核 / Core Architect**：把握项目全局、阶段（Phase）、关键里程碑（Gate）与架构边界，防止多轮开发后跑偏；不写日常业务代码。
- **司策令 / Mission Planner**：把 Mission 拆成可执行、可验收的小 TASK，派发给执造者并独立审查结果（`PASS / REWORK / BLOCKED / ESCALATE`）；遇到需人类拍板的事项时登记挂起并切线推进无依赖任务。
- **执造者 / Build Executor**：唯一正式业务代码写入者，专注实现、测试、修 Bug 和提交 Commit，不能给自己打 `PASS`。
- **外参师 / External Advisor（可选增强）**：位于日常开发链之外，可在关键节点通过本地跨工具只读 CLI（如 Claude Code / Gemini CLI）或可选 MCP 读取真实工程证据，提供独立第二视角。

日常接力遵循事件驱动：`SEND → YIELD → WAKE → ACT`，发送后让出执行权，不空转轮询。

<details>
<summary>展开查看四角色详细职责与设计理念</summary>

### 天枢核 · Core Architect
<p align="center">
  <img src="docs/images/roles/core-architect.png" alt="天枢核：把握全局与项目方向" width="80%">
</p>
负责维护总体方向、发布 Mission、管理 Phase/Gate、保护决策与 NO-GO 边界，并在初始化时绑定当前原始对话为唯一天枢核、只新建司策令与执造者。

### 司策令 · Mission Planner
<p align="center">
  <img src="docs/images/roles/mission-planner.png" alt="司策令：拆解任务与独立验收" width="80%">
</p>
负责 Mission 拆解、TASK Contract、派发、接收 Handoff、独立 Review 以及挂起待人批事项后切线推进其他无依赖任务。

### 执造者 · Build Executor
<p align="center">
  <img src="docs/images/roles/build-executor.png" alt="执造者：实现代码与测试" width="80%">
</p>
唯一正式业务代码写入者，负责编码、测试、调试、Commit 和提交结构化 Handoff，不能自己验收自己的工作。

### 外参师 · External Advisor（可选）
<p align="center">
  <img src="docs/images/roles/external-advisor.png" alt="外参师：局外观局，独立审查" width="80%">
</p>
在关键阶段、连续返工或架构争议时，以本地跨工具只读审查（无需 MCP）或可选 MCP 提供独立工程证据复核。

</details>

---

## 核心特性

1. **Team-First 可见三对话接力（`TEAM_FIRST_BOOTSTRAP`）**：当前原始 Codex 对话直接绑定唯一天枢核，只新建司策令与执造者两个可见对话并完成真实 HELLO/ACK 通信核验，绝不创建第二个天枢核。
2. **挂起不卡死（Park & Pivot）**：遇到必须由人决定的高风险事项，登记到 `.ai-governance/PENDING-HUMAN-APPROVALS.md` 后合法切去推进其他无依赖任务，同时禁止偷偷重启未获批的原任务。
3. **单一业务代码写入者（Single Writer）**：避免多角色抢写覆盖与自我验收。
4. **事件驱动无轮询**：遵循 `SEND → YIELD → WAKE → ACT`，不靠死循环等待消耗额度。
5. **可恢复与状态瘦身**：保留原始事件日志与快照对账，活跃状态文件只保留当前 Mission 摘要，支持中断后从原进度无缝恢复。

---

## 版本与验证边界

- [v0.1.7（当前公开测试版）](https://github.com/nf2huochao/AI-Dev-Governance/releases/tag/v0.1.7)：取消强制 MCP 启动阻断，外参师支持可选本地跨工具只读审查；新增「挂起不卡死（Park & Pivot）」与《等你回来批》清单及恢复、取消和结项校验；优化角色绑定校验，修复 Windows PowerShell 5.1 中文编码，简化首次使用流程。
- [v0.1.6](https://github.com/nf2huochao/AI-Dev-Governance/releases/tag/v0.1.6)：恢复误判修复、任务状态对账与安装来源提示。
- [v0.1.5](https://github.com/nf2huochao/AI-Dev-Governance/releases/tag/v0.1.5) / [v0.1.4](https://github.com/nf2huochao/AI-Dev-Governance/releases/tag/v0.1.4) / [v0.1.3](https://github.com/nf2huochao/AI-Dev-Governance/releases/tag/v0.1.3) / [v0.1.2](https://github.com/nf2huochao/AI-Dev-Governance/releases/tag/v0.1.2) / [v0.1.1](https://github.com/nf2huochao/AI-Dev-Governance/releases/tag/v0.1.1) / [v0.1.0](https://github.com/nf2huochao/AI-Dev-Governance/releases/tag/v0.1.0)（历史公开测试版；与原 `v0.1.0-beta.1` 使用同一份代码）。完整记录见 [CHANGELOG.md](CHANGELOG.md)。

> **诚实边界（`EXTERNAL_VALIDATION_IN_PROGRESS`）**：
> 本仓库的全部自动化测试验证的是本地规则、状态机、安装清单与恢复脚本的确定性行为；不等于所有 Codex 版本上的真实跨对话唤醒、自动发现或外部 MCP 连接均已在陌生环境验证通过。提交 Issue 或日志前请务必清除密钥、Token、Cookie 和私人业务数据。

---

## 文档与反馈

- [首次使用指南](docs/FIRST-USE-ONBOARDING.zh-CN.md) · [项目规划提示词](docs/PROJECT-PLANNING-PROMPT.zh-CN.md) · [外参师可选审查指南](docs/MCP-EXTERNAL-ADVISOR-SETUP.zh-CN.md) · [故障恢复说明](docs/FAILURE-RECOVERY.zh-CN.md)
- [GitHub Issues](https://github.com/nf2huochao/AI-Dev-Governance/issues) · 开源协议：[Apache License 2.0](LICENSE)
