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
