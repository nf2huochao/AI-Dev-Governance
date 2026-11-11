# AI Dev Governance v0.1.6 — Public Beta

本次修复真实使用中出现的恢复误判和任务状态脱节，并改进安装来源提示及交接说明。四角色默认职责、Single Writer、独立验收和 MCP 边界保持。

## 更新内容

- **恢复入口**：业务任务的 RECOVERY_ACK 不再被误当作团队初始化握手；真正尚未完成的团队恢复仍保持阻断，不能借旧握手通过。
- **任务状态对账**：同时读取事件日志及 CURRENT_TASK / RELAY_STATE 快照。发现不一致时显示两处证据，current_task 留空，进入核对流程；不自动选旧任务重发、不按编号大小猜进度、不补造历史。
- **安装来源**：恢复时自动只读列出同名安装、版本及未知旧测试副本；区分正在检查的源码包、已安装版本和项目采用版本，不自动覆盖或迁移。
- **交接与审查**：明确已授权的开发者间交付同样发送后让出；最近对话摘要看不到消息不等于发送失败。用户直接调整职责时说明实施者和独立审查归属，保留已有批准。
- **更简明的状态**：当前快照列出证据、日志缺口、审查责任及下一步，历史通过已有索引引用，避免堆叠多份“最新状态”。

## 兼容与验证边界

PowerShell 7.6.9 完整回归 20/20 通过；Windows PowerShell 5.1 完整复跑 20/20 通过；恢复专项在两个版本均 12/12 通过。5.1 首轮有两项旧握手测试断言失败，单项及全套复查未复现，已保留本地失败记录并补充断言诊断，没有增加自动重试或放宽验收。

规则版本检查 JSON 新增 `checked_package_version` 和 `checked_package_path`。旧 `installed_package_version` 保留为兼容别名；新调用者应使用明确的新字段。该值表示执行检查脚本的包，并不证明全局安装已更新。

现役项目不会因为发布而改变。请在任务边界比较定制规则和历史，按已有授权备份迁移。历史记录缺口需要原始交接核实；新版不会将旧日志改成 PASS，也不会恢复已归档对话。

本地脚本测试、远程下载和安装包检查均不能证明新版本在所有 Codex 环境自动发现、回唤、多对话通信或 MCP 连接成功；这些能力仍需真实环境验证。

## 安装

将这句话复制给 Codex：

> 请从 https://github.com/nf2huochao/AI-Dev-Governance 的 v0.1.6 安装 ai-dev-governance。先检查同名安装和实际来源，已有版本先按获批方案备份，不直接覆盖；现役项目只读比对，不重建角色、不改写历史。

## English

This public beta fixes recovery that mistook a business-task ACK for a team handshake. It compares the logged task with current task snapshots and withholds the task-to-resume conclusion when they disagree. Incomplete team recovery remains blocked; no historical events are rewritten or invented.

Onboarding now reports duplicate installations and package sources read-only. The policy comparison JSON adds `checked_package_version` and `checked_package_path`; `installed_package_version` remains a deprecated compatibility alias. The checked source package, installed Skill, and a project's adopted rules are distinct.

Guidance also clarifies send/yield behavior for authorized developer-to-developer handoffs, implementation versus independent review when a user changes assignments, and concise current-state snapshots. Running projects and existing installations are not automatically migrated. Real Codex discovery, multi-chat wake-up and MCP still require environment-specific validation.

Validation: 20/20 test files passed on PowerShell 7.6.9 and on the full Windows PowerShell 5.1 rerun; the recovery suite passed 12/12 on both. Two older handshake assertions failed in the initial 5.1 run but did not reproduce individually or in the full rerun. Failure diagnostics were improved; assertions were not relaxed and no automatic retry was added.
