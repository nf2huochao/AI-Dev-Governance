# 治理巡检 / Watchdog

## 1. Purpose

Watchdog 是天枢核执行的轻量治理巡检，用于发现接力断链、方向偏离、重复失败、架构漂移和错误恢复。

它不代替开发、不代替 Review、不代替 External Advisor 的独立审查，也不要求正常状态下频繁发消息。

Watchdog 遵循 **No polling. Work on events.** 它只在真实的 20 分钟触发、明确治理事件或恢复请求到达时执行，不通过连续查询等待任何角色完成。

## 2. Twenty-minute inspection

从开发开始后，每 20 分钟执行一次轻量检查。每次只检查：

1. 当前 Phase 是什么？
2. 当前 Gate 是什么？
3. 当前 Mission 是什么？
4. 当前 TASK 是否直接推进当前 Gate？
5. 是否出现范围扩大？
6. 是否进入 V0.1 非目标？
7. 是否重复修同一根因？
8. 是否重新打开已关闭问题？
9. 是否出现第二套实现或临时旁路？
10. 是否有人越过角色边界？
11. 是否出现“自己实现、自己验收”？
12. 是否 PASS 后继续无边界扩张？
13. 是否已经 BLOCKED 但仍不断盲试？
14. 当前仓库是否可解释、可恢复？
15. 当前动作真正归谁：Executor 工作、Planner Review，还是 Core 自己审 Gate/发布获批后继 Mission？
16. 局部 PASS 是否仍缺用户目标所需的真实接通/完整流程证据？

正常时：保持静默，继续开发。

正常巡检只执行一轮轻量检查，记录 `WATCHDOG: CLEAR` 后立即结束本轮；不得使用 `sleep`、循环读取线程状态或持续等待恢复结果。先读取当前治理文件、最近接力事件和已保存的交付/Review；这些证据足够判断时不查询角色对话。仅当具体证据缺口影响巡检结论时，对相关角色做一次定向状态读取并记录原因；不要把每 20 分钟触发理解为每次都要对所有角色调用 `wait_threads -timeoutMs 0`。

没有越权不等于推进正常。收到 MISSION_COMPLETE 但 Core 尚未审 Gate 时，明确 CORE_REVIEW_DUE；Gate 已真实通过、仍有获批工作且没有后继 Mission 时，明确 MISSION_DISPATCH_DUE。这些是 Core 自身待办，不记成 WAITING_HUMAN 或仅 CLEAR。本轮只处理一项范围内治理动作，或给出具体证据缺口、责任人和下一合法触发；不能代 Planner 验业务、跳过独立证据或未经批准推进阶段。

真正的 WAITING_HUMAN 应有已向用户提出的具体问题和受影响范围；某条真实连接/人工点验受阻，不暂停无依赖的获批开发。已批准的人类替代审查决定要按真实来源核实，不能在恢复时忽略，也不能把它标成 MCP 通过。巡检证据记录 Next Action Owner / Next Action / Trigger，避免下一轮重读全部历史或重复发同一恢复消息。

## 3. Evidence required

巡检只使用当前可追溯证据：

- 当前治理文件；
- 当前 Mission 和 TASK Contract；
- Relay Events；
- 代码改动和 Commit；
- 测试和执行结果；
- 已记录的 Decision、NO-GO 和 Closed Issue。

“大家都同意”“状态看起来正常”不是方向正确的证据。

## 4. Healthy relay, wrong work detection

Watchdog 必须将以下两件事分开判断：

```text
Relay Health:      DISPATCH → ACK → WORKING → HANDOFF → REVIEW → PASS
Mission Alignment: 当前 TASK 是否实际推进当前 Mission
```

即使 Relay Health 为 PASS，只要 Mission Alignment 为 NO 或 UNCLEAR，就必须标记 Deviation，不得把接力顺畅当作治理通过。

## 5. Response protocol

### Normal

```text
WATCHDOG: CLEAR
Reason:
Next Check:
```

保持静默，不向普通接力插入新任务。

### Deviation

```text
WATCHDOG: DEVIATION
Current Phase:
Current Gate:
Current Mission:
Current Task:
Evidence:
Deviation:
Required Action: PAUSE CURRENT ROUTE
Unaffected Work:
```

然后：

1. 暂停当前偏离路线；
2. 让司策令收缩或重排 TASK；
3. 必要时请求外参师独立审查；
4. 重新执行 Deviation Gate；
5. 条件清楚后才 RESUME。

如果需要恢复，Watchdog 只发送一次定向恢复消息；发送后立即 `YIELD`。接收方的真实回传或下一次合法调度事件负责 `WAKE` 后续处理。平台没有真实回唤能力时，记录 `CAPABILITY GAP` 并 `BLOCKED`，不得用轮询替代。

## 6. Anti-loop rules

- 同一根因连续两次修复失败，停止盲试并 ESCALATE。
- 已 BLOCKED 的任务没有新输入时保持等待，不重复执行相同动作。
- 已 PASS 的任务不能继续无边界扩张。
- 已 CLOSED 的问题没有新证据不能重开。
- NO-GO 路线不能通过换名称或换 TASK-ID 重新进入。

## 持续并行开发

每次真实巡检仅一次读取 check-relay.ps1 -RollingStatus。比对真实事件与 idle、next，识别有可领任务却未续派、已解除依赖、blocked 未恢复、pending_review 漏审及 pending_merge 积压。reconcile_send 先核实原回执，不盲目补发。只通知责任角色一次，随后 YIELD。无授权、无独立项或正常在途不催办。 见[持续并行协议](rolling-work.md)。
