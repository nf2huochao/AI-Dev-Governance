# 等你回来批 / Pending Human Approvals

- Project ID: `{{PROJECT_ID}}`
- Project Name: `{{PROJECT_NAME}}`

当开发遇到必须由 Human Governor 拍板的高风险决定（如方案选型、凭据/付费、正式发布、核心架构变更）时，司策令或天枢核将事项登记在此，挂起受影响任务，并优先切去推进不依赖该决定的其他独立任务，不让整个团队空等。

## 待审批事项 / Waiting for Human

| Approval ID | Parked Task | 需要决定的事项 | 推荐方案与原因 | 被阻断范围 | 当前已切去做的替代任务 | Status |
|---|---|---|---|---|---|---|
| (暂无) | - | - | - | - | - | - |

## 已处理记录 / Resolved

| Approval ID | Parked Task | 需要决定的事项 | 推荐方案与原因 | 被阻断范围 | 当前已切去做的替代任务 | Status |
|---|---|---|---|---|---|---|

> 保留原始登记行（任务 ID 使用无格式的完整 ID）。获批或取消后，将原行移至此表并保留对应决定记录；不要删除历史。`resolution_ref` 指向项目内独立的决定文件，包含 `PROJECT_ID`、`TASK_ID`、`DECISION: APPROVED` 或 `DECISION: CANCELLED`、`HUMAN_DECISION_REF`（真实用户决定的引用）。司策令核对原始决定后才恢复任务或登记 `PARKED_TASK_CANCELLED`。表格和决定文件只能提供本地结构证据。
