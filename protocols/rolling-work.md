# 持续并行开发 · AIDG-ROLLING-20261216

## 什么时候可以分线

默认关闭。只在已启动的项目内，由天枢核核对用户的原始明确指令、授权期限、任务范围、平台能力和费用边界。用户只批准一次就限定一个 TASK。明确说“本项目持续使用”才允许跨任务复用。普通免打扰、曾经开过、模板示例和“继续开发”均不能替代授权。暂停、撤回、人工接管、资源上限、范围变化或项目切换立即停止新派发。授权不随副本、目录迁移或角色记忆转移。不创建额外治理角色，不改 Bootstrap。用户不用填表。

示例：用户明确允许本项目持续并行，最多两名子执行者。天枢核在项目内保存只读授权摘要，以下值仅示意，必须换成真实项目、实际可用型号、推理档和可追溯的用户原话引用。人数只计子执行者。不能满足配置时停分线，不擅自改模型或增加费用。

```json
{"scope":"PROJECT","project_id":"P","project_path":"<工作区绝对路径>","max_workers":2,"model":"<已批准型号>","effort":"<已批准推理档>","human_ref":"<原始批准引用>"}
```

`TASK` 范围另填 `task_id`。审批记录不能认证用户身份。先核实原件，再记 GRANT。配置变更先停止派发、核实未确认的发送、收回写权、核实旧工作者退出并 RETIRE，后续使用新授权编号。旧任务不改合同，若原合同写明“一次”或“禁止分线”，先交司策令核对真实许可和修订范围。

## 派单与续派

一个正式 TASK 对应一个有序队列。司策令派发前指定可独立检验的目标、互斥文件清单、依赖、验收及停止条件。TASK 合同省略下列两行即走普通流程。明确允许的后续 TASK 引用原授权编号，重新列出本次队列。

```text
Parallel Grant: G1
Work Queue JSON: [{"id":"A","goal":"修复导入","files":["src/import.ps1"],"after":[]},{"id":"B","goal":"修复导出","files":["src/export.ps1"],"after":[]},{"id":"C","goal":"核对导入输出","files":["tests/import.ps1"],"after":["A"]}]
```

只列项目内具体文件，目录、通配符、链接、别名、治理文件不能占用。依赖必须指向前项，合并才释放。司策令核对后由执造者为各线提供隔离副本或补丁区。分线不能直接写正式树、改审批、再委派或自己验收。主执造者不同时写已占用文件。跨线共用的配置、生成物和集成测试归主执造者串行处理。

每次收到真实 WORKING、分线交付、退修、解除阻断、合并、容量释放或恢复事件，都要检查下一项。示例命令在技能目录执行，`$project` 是已核实的项目路径。

```powershell
$plan = & ./scripts/check-relay.ps1 -ProjectPath $project -RollingStatus | ConvertFrom-Json
$plan.next
```

写入器在成功追加且有下一项时附带 `ROLLING_NEXT_CANDIDATE`，司策令将预留成功的编号和范围交主执造者。候选不等于已预留或已派发。真实发送后仍然 YIELD，不因候选提示轮询。

1. 先核对平台原始事件、当前授权、停止条件和文件归属。司策令用现有 `add-relay-event.ps1` 按真实发生顺序记账，沿用日志哈希和唯一事件 ID。执造者依 `next` 的线号、文件、工作者、配置和授权编号落实 RESERVE。**先成功预留，再调用原生工具**。预留是本地决定，不证明消息已发。出现写入冲突或重复返回时不执行旧动作。
2. 空闲工作者优先；原作者在忙时保留返修，先做其他独立项。确认旧工作者不可用、停止写入后才释放。NEW 只代表尚有余量且没有合适的空闲者。没有独立工作就不补人。检查使用的是平台真实子执行者句柄，不把它写入 ROLE-MAP。
3. 执造者在同一次调度中先预留互不冲突的项，按平台支持的方式成批派送。若只能单发，发送后 YIELD，下一真实事件再处理。记录 SENT 原始回执后结束该轮。发送未确认保留 RESERVED，恢复先核实，不重发。没有回唤能力按 CAPABILITY GAP 处理，禁止轮询、sleep、反复发送。只有实际接收执行后的原件才能记交付。
4. 子执行者交付后释放人，文件仍保留至评审和合并。执造者在交审前安排本轮可安全续派的其他线，司策令逐批核查原件、失败样本、越界和最新版本。RETURN 只退有问题的项。ACCEPT 后主执造者合并、复测并记录 MERGE。跨线影响先停相关项，已合并依赖受影响时升级重新评估。分批审查不写正式 HANDOFF/REVIEW/PASS。全部合并后再走主任务完整交接和独立验收。
5. 正式 REWORK 回到 WORKING 后，在原队列内 REOPEN 受影响的已合并项，并优先复用原作者。不得扩大修复范围或一律禁止再分线。项目撤权或无法并行时先确认无在途写入，处理已交审项，由司策令记录 SERIAL，主执造者按原合同接回剩余工作。SERIAL 不解除依赖、阻断或验收要求。无法继续就走原 BLOCKED/ESCALATE。

## 单一事件日志

只使用 schema 2 的 `WORK_LINE` 控制事件。沿用原项目内 `RELAY_EVENTS.jsonl`，不计入正式 TASK 数。字段为 `schema_version,event,event_id,project_id,execution_id,role_id,thread_id,evidence,evidence_ref,action`。角色、线程填行动的实际来源，司策令按原协议归档。项目控制用独立执行编号；任务内动作另带当前 `mission_id,task_id` 和本轮 `execution_id`。证据为项目内不可覆盖的文件，由写入器计算 line_sha256，不自行填写。字段不能证明授权或送达。

| 行动来源 | action | 内容 |
| --- | --- | --- |
| 天枢核 | GRANT / REVOKE | GRANT 的 event_id 即授权编号，evidence_ref 指向授权摘要。撤销提供原始撤回记录 |
| 执造者 | RESERVE | line_id、worker_id（真实旧句柄或 NEW）、grant_id、model、effort。event_id 即本次 attempt_id |
| 执造者 | SENT | line_id、attempt_id、真实 worker_id 与原始发送回执 |
| 执造者 | DELIVER / BLOCK / LOST | 同一 line_id、attempt_id、worker_id。DELIVER 带实际 files 数组和交付原件。BLOCK 确认停止占用。LOST 须确认发送失败或执行者确实不可用且已解除写权 |
| 执造者 | RETIRE | worker_id，已确认退出的空闲工作者 |
| 司策令 | ACCEPT / RETURN / REOPEN / UNBLOCK | line_id、attempt_id 与独立评审、返修或解除依据 |
| 执造者 | MERGE | line_id、attempt_id，合并版本及复测原件 |
| 司策令 | SERIAL | 已收回分线、未完成清单、阻断与接回依据 |

## 恢复与巡检

恢复先回放日志，核实 `reconcile_send`、在途执行和文件所有权，再检查 `pending_review`、`pending_merge`、`blocked`、`dependencies_cleared` 和 `idle`。有真实可领工作且 `ready_to_refill` 为真，执造者在当前授权内按 next 续派。发现漏审由司策令处理。巡检只做一次定向提醒，发送即让出。队列为空、身份不明、工作区不符或未授权时不自动建人。文件互斥是调度校验，隔离、权限和写入停止仍要由宿主落实。
