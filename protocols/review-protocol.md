# 验收协议 / Review Protocol

## 1. Review authority

司策令负责当前 TASK 的正式 Review，但不能把自己的规划判断当成事实，也不能由执造者自我验收。

执造者提供实现和 Evidence；司策令依据 TASK Contract 检查；天枢核负责 Mission、Gate 和架构层治理；外参师在需要时独立读取真实工程证据。

## 2. Review Contract

```text
REVIEW
PROJECT_ID:
TASK_ID:
Reviewer: Mission Planner
Outcome ID:
Acceptance Criteria:
Evidence Checked:
Tests Checked:
Counter Evidence Checked:
Scope Check:
Required Delivery Level: IMPLEMENTED | ISOLATED_TESTED | LIVE_CONNECTED | USER_ACCEPTED
Achieved Delivery Level:
Core End-to-End Evidence:
Real Integration Status: VERIFIED | NOT_TESTED | BLOCKED
Remaining Delivery Blockers:
Decision: PASS | REWORK | BLOCKED | ESCALATE
Reason:
Next Action:
```

Review 必须检查实际改动、Commit、测试结果、Counter Evidence、已知限制和是否超出 Scope。

按原用户的使用方式核对约定结果。新任务的 `Outcome ID` 必须与合同和本轮交接一致。逐项核对预期、观测值、反例和未完成项。`Achieved Delivery Level` 只列有证据的层级，多项用英文逗号分隔，不从一个层级推断另一个。`Core End-to-End Evidence` 填本项目内相对文件路径，里面列出此次实际核验的依据。涉及用户判断要核对原始反馈，不代签。

新任务记 PASS 前，写入器会比对派发的层级、最近一次交接和最终 `review_ref` 中的 `Decision: PASS`、层级与证据路径。独立读取和判断由司策令负责，脚本无法认证内容真实性。证据不足可以 REWORK、BLOCKED 或 ESCALATE，不能降低标准或覆盖旧文件。
交付层级是证据说明，不增加新的 PASS 状态或角色权限。TASK Contract 在派发前明确 Required Delivery Level 与核心完整流程：例如真实输入经生产链路到用户可见结果；不能在交付后把真实接通目标降成隔离测试通过。实现、隔离测试、真实连接与用户验收分别举证，未知保持未知。

先安排能证明核心、非平庸完整流程的工作，再扩展周边功能；已有真实权限缺口只阻断相关连接步骤，不靠堆 UI/fixture PASS 替代，也不扩大凭据/联网权限。局部 TASK 的 PASS 不表示产品功能完整：天枢核依据用户目标核对未接通/未验收清单，再决定 Mission/Gate，不以 PASS 数或测试数量替代可用性。

## 3. PASS

只有在以下条件同时成立时才允许 PASS：

- 每条 Acceptance Criteria 都有对应证据；
- 测试结果与结论一致；
- 改动没有越过 Scope 或 Out of Scope；
- 没有用 Mock/Fixture 冒充真实闭环；
- 没有未披露的阻断或高风险限制；
- 当前 TASK 仍服务当前 Mission。

PASS 后有当前 Mission 内的真实剩余工作才派下一 TASK；目标满足则提交 MISSION_COMPLETE 给天枢核并 YIELD，等待 Gate / 新 Mission，不凑任务、不自动通过 Gate。

## 4. REWORK

REWORK 只适用于：缺陷明确、根因明确、仍在当前 TASK Scope 内、可通过一次针对性修正完成。

REWORK 必须写明：

```text
REWORK
TASK-ID:
Defect:
Root Cause:
Required Change:
Out of Scope:
Recheck Criteria:
```

禁止用 REWORK 重新设计整个系统、扩大 Mission 或增加第二套实现。第二次及以上围绕同一根因失败，应 ESCALATE。

## 5. BLOCKED

BLOCKED 表示无法在当前条件下安全继续，例如缺少真实依赖、必要证据、外部环境、权限或存在架构冲突。

BLOCKED 必须写明：

```text
BLOCKED
TASK-ID:
Blocking Condition:
Evidence:
Attempted Actions:
Required Input or Decision:
Unaffected Scope:
```

不能用“继续试”替代 BLOCKED，也不能用假测试结果解除阻断。

## 6. ESCALATE

以下情况应 ESCALATE：

- 连续 REWORK；
- 重大架构冲突；
- 司策令无法判断验收；
- 发现任务实际服务错误 Mission；
- 需要 Human Governor 授权；
- 怀疑多个角色都在错误方向上正常接力。

司策令先升级给天枢核；天枢核判断是否需要外参师独立审查或 Human Governor 决策。

## 7. Self-review prevention

- Build Executor 只能提交 HANDOFF，不能输出正式 PASS。
- Mission Planner 只能验收 Build Executor 的 Handoff，不能把自己写的规划当作实现证据。
- Core Architect 只能做治理和 Gate 判断，不能把自己的判断当作代码事实。
- External Advisor 的 Advisory 也不能替代 Human Governor 的最终授权。

## 8. 用户直接改变本轮分工

用户明确让某个治理对话直接开发、人工派单或使用多个执造者时，先核对这条真实指令及文件责任范围。已有明确授权不反复确认，也不能机械当作角色违规。用一句话说明本次实施者、独立审查者（未指定则待指定）和适用范围，并在现有 DECISIONS/RELAY_STATE 引用该批准；不覆盖原绑定、不默认永久改变四角色职责。

由原审查者亲自实现的工作只能报告自查和待独立审查，不能再由它给自己的实现做正式 PASS。多人开发仍须明确互不重叠的文件责任和最终整合人。若用户只暂停自动派单，保留当前状态并停止自主 DISPATCH，不补造自动接力历史。

## 9. 逐项验收 / Per-criterion review

多项关键要求、易复发、高风险或需用户验收的新任务使用本节。简单低风险任务保留原流程。历史任务不追填。用户只需说明目标并在必要时作判断，记录工作由团队完成。

### 派发前

司策令从已批准的原文核对每项要求。先想清楚什么情况会证明结果没达到，再看实现说明。例：保存后界面仍显示笔记，可能只是内容留在内存中。应关闭程序，在不给原文的情况下重新打开。复现要在授权范围内，不能为了验证擅自发送、付款或写入生产。

沿用 schema 2 的 TASK Contract、项目与任务标识，DISPATCH 带 `outcome_id` 和 `required_delivery_level`。示例为合同中的相关字段。`Requirement Ref` 指向本项目内已批准、保留版本的原文，不能使用不断更新的工作快照。`Criteria JSON` 写在一行。

```text
Outcome ID: SAVE
Required Delivery Level: ISOLATED_TESTED
Acceptance Criteria: Reopen the saved note in a fresh process and compare its text.
Stop Condition: One fresh process read, preserve any mismatch.
Review Mode: PER_CRITERION
Requirement Ref: requirements/notes-v1.md
Criteria JSON: [{"id":"REOPEN","method":"EXACT_TEXT","expected":"note-42"}]
```

- 每项 id 唯一，1–48 位，英文或数字开头，可含短横线、下划线。每项都写明 expected。
- `EXACT_TEXT` 用不同文件保留每个检查的原始 UTF-8 输出，区分大小写、空格和换行。保留真实输出，不能把期望值复制过去。
- `REVIEW` 适合版式等专业判断，记录 observation、reason 和可追溯的证据。非文本成果提供可读记录及受控原件引用，评审者须打开原件核实。
- `USER` 另需 feedback_ref 指向经授权留存的反馈记录，核实真实发言、版本及批准范围。要求 USER_ACCEPTED 时至少有一项 USER。没有反馈就保留待验，不能替用户决定。

### 交接与验收

执造者在原 HANDOFF 中增写 `Build Ref: fixed`（示例，实际填写本次可核实的提交或产物版本）。提供真实观测、交付层级及失败记录。司策令独立查看原件，必要时复现，再写 REVIEW。通过时上述 Review Contract 中的 `Core End-to-End Evidence` 指向以下格式的 JSON 文件。示例标识仅用于说明，实际取自当前项目、执行、最近交接事件和评审者绑定。

```json
{
  "project_id": "sample", "task_id": "T1", "execution_id": "run-T1",
  "outcome_id": "SAVE", "handoff_event_id": "HANDOFF-2",
  "reviewer_thread_id": "tp", "build_ref": "fixed", "unresolved": [],
  "checks": [
    {
      "id": "REOPEN", "evidence_ref": "fixed-reopen.txt", "observation": "note-42",
      "counter_check": "Read in a new process without supplying the original text",
      "counter_result": "CLEAR", "verdict": "PASS"
    }
  ]
}
```

每项只出现一次。逐项说明反例如何检查及实际观察。精确文本要求文件内容、观测和预期三者相同。未解决的反例、缺失证据或版本不符不能判通过。缺陷交 REWORK，缺条件走 BLOCKED，标准冲突或需决策走 ESCALATE。新交接使用新文件，保留失败证据。最终 PASS 引用同一位评审者这次通过的 review_ref。

写入器记录要求、清单、逐项证据及反馈文件指纹。回放发现变动先找回原件，不能重写历史。旧任务和简单任务不计入逐项验收数。脚本只核对已列条件，无法判断遗漏了哪些用户需求、原件是否真实、评审是否独立或用户是否满意。天枢核在 Gate 核对原文与遗漏，涉及重大分歧按外审规则处理，必要审查未完成就保留待验。

## 持续并行开发

批次按 line_id 和本次 attempt_id 核对原件，验收结论只适用这次交付。司策令 ACCEPT 或 RETURN，主执造者负责 MERGE 和集成复测。分线通过不能替代主任务的 REVIEW、逐项验收和用户确认。 见[持续并行协议](rolling-work.md)。

SOURCE_EXCERPT、COPY_RULES、SCALE_INTEGER 复用逐项验收；派发时锁定原始来源，评审时检查对应成果。 见[通用工作治理](../protocols/general-work.md)。
