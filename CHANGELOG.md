# 更新说明 / Changelog

## 未发布 / Unreleased

### v1.2.0 候选 · [通用工作治理 / General work](protocols/general-work.md)

草稿只读核查，正式验收复用逐项证据与恢复机制。支持引文出处、文案约束和整数倍测算。真实使用反馈待核实。

Read-only draft checks and formal criterion review now share source, copy and integer scaling checks. User acceptance remains pending.

可通过 [草稿检查脚本](scripts/check-work-draft.ps1) 只读核对材料。[回归用例](tests/phase-12-general-work.ps1)覆盖来源被替换、禁用词、单位错误、退回纠正和记录回放。

The [draft checker](scripts/check-work-draft.ps1) reads local files only. [Regression tests](tests/phase-12-general-work.ps1) cover source changes, prohibited phrases, unit mismatches, corrections and replay.

### 持续并行开发 / Parallel work across tasks

- 在明确授权的项目内复用空闲执行者，支持单次或持续授权，以及人数上限、模型和推理档。返修优先交回原作者。
- 分批交审时继续处理独立工作。检查文件占用、依赖和重复派发。中断恢复时先核对未确认的发送和待审项。
- 本地 PowerShell 已验证续派和返修。真实 Codex 子智能体的派发与唤醒仍待验证。详见[持续并行协议](protocols/rolling-work.md)。

With explicit permission, reuse idle workers within a project, cap the team size and configure the model and reasoning effort. Independent work can continue during review. The scheduler checks file ownership, dependencies and duplicate assignments, prioritizes the original author for fixes, and flags unconfirmed sends on recovery. Local PowerShell tests cover reassignment and rework. Live Codex subagent dispatch and wake-up remain unverified.

## 2026-12-16 · 仓库更名 / Repository rename

仓库已更名为 [AI-DG](https://github.com/nf2huochao/AI-DG)。调用名 $AIDG 和已发布的安装包保持不变，无需重装。

The repository is now AI-DG. Existing installations, the $AIDG command and published ZIPs are unchanged.

## v1.1.0 · 2026-12-16（公开测试）

[发行说明 / Release notes](docs/RELEASE-v1.1.0.md) · [下载运行包](https://github.com/nf2huochao/AI-DG/releases/download/v1.1.0/ai-dev-governance-v1.1.0.zip) · [与 v1.0.1 比较](https://github.com/nf2huochao/AI-DG/compare/v1.0.1...v1.1.0)

- 关键任务先约定逐项验收标准。评审要匹配当前交接、交付版本和验收对话，逐项给出观测结果与反例检查。
- 精确文本由脚本对照原始输出。专业判断要说明理由，用户验收要保留反馈来源。脚本不能认证意见、身份或授权。
- 写入时记录要求与证据的文件指纹，回放时检查变动。保留简单任务的短流程及历史记录，单独统计逐项验收覆盖数。

Per-criterion review links expectations to the current handoff, build and raw evidence. Exact text can be checked automatically. Human judgment and platform identity still require independent verification.

## v1.0.1 · 2026-12-14（公开测试）

[发行说明 / Release notes](docs/RELEASE-v1.0.1.md) · [下载运行包](https://github.com/nf2huochao/AI-DG/releases/download/v1.0.1/ai-dev-governance-v1.0.1.zip) · [与 v1.0.0 比较](https://github.com/nf2huochao/AI-DG/compare/v1.0.0...v1.0.1)

- 可按编号追查决定来源、版本和相关派单。支持临时暂停、停用和失败经验的再试条件。项目经验保留在项目内。
- 同一成果依赖多个输入时，复核按失效版本逐项记录。后续变化不会被旧复核自动消除。已结项后的变化交天枢核评估。
- 新派单、交接、评审和关键结果记录文件指纹。明确要求返工的评审不能直接改用另一份通过文件。
- 恢复时分开核对旧对话与新目标，检查换绑记录、真实创建及两组握手的结构。修正历史快照误报、跨 Mission 派单和索引丢失的提示。
- Existing projects keep their history. New events record coverage and artifact fingerprints. Trace affected tasks, preserve separate historical bindings and require a new review after a negative decision. Local checks cannot authenticate platform activity or user approval.

## v1.0.0 · 2026-12-14（公开测试）

[发行说明 / Release notes](docs/RELEASE-v1.0.0.md) · [下载运行包](https://github.com/nf2huochao/AI-DG/releases/download/v1.0.0/ai-dev-governance-v1.0.0.zip) · [与 v0.1.7 比较](https://github.com/nf2huochao/AI-DG/compare/v0.1.7...v1.0.0)

### 新增

- Codex 调用名改为 `$AIDG`（全大写），中文显示名为 **AI开发治理局**。安装检查同时识别 AIDG 和旧名 ai-dev-governance，保留已有版本，避免重复安装。
- 内置提示词先行者（Prompt Pioneer）。只要提示词时无需建项目，按需一次问一件事。可跳过、代选、局部修改或直接生成。项目模式沿用已有答案，直接起草项目摘要。
- 项目记忆按项目保存需求、决定、事实及经验的来源和版本。依据过期、被撤销、被替换或原件变化时，沿已登记的依赖指出受影响任务。未登记的历史工作需补查。
- 新任务可以从派发到验收关联同一用户结果。已填用户结果的当前任务组不允许漏标新派单。约定交付层级、实际观察、停止条件与证据路径一并核对。

### 修复与兼容性

- 统一初始化、恢复和启动检查的摘要判断，拒绝把规划提示词中的批准示例或互相矛盾的状态当作有效批准标记。用户实际授权仍需核实。
- 防止空白验收字段误读下一行。交付层级不符、结果编号错位或本地证据缺失时，阻止关联任务记为通过，保留返工记录。
- 角色恢复会带回目标、待验证假设和停止条件。旧项目不自动迁移，旧日志不改写。四角色分工与外参师可选规则保持不变。
- 更新中英文首页、配图、首次使用与恢复说明。版本号为 1.0.0，仍按公开测试版发布。

## v0.1.7 · 2026-11-30（减负与无人值守体验升级，公开测试）

- 取消强制 ChatGPT MCP 启动阻断：`check-startup-readiness.ps1` 中 `-McpEvidencePath` 改为可选，外参师升级为可选的本地跨工具只读审查（如 Claude Code / Gemini CLI 直接读 `git diff`）或可选 MCP。
- 正式打通「挂起不卡死（Park & Pivot）」机制：新增 `.ai-governance/PENDING-HUMAN-APPROVALS.md`（《等你回来批》清单），状态机与 `check-relay.ps1` 支持 `ESCALATE → DISPATCH` 通过 `parked_ref` + `parked_task_id` 合法切去推进其他无依赖任务，同时禁止借此偷偷重启原挂起任务；启动时一次性约定免打扰安全授权边界。
- 修复 `check-relay.ps1` 循环内对每条严格事件重复调用 `check-role-bindings.ps1` 的性能缺陷，改为单次校验；补充活跃状态文件瘦身规则。
- 重构中英文 README 首屏与首次使用指南，面向已在用 Codex 连续开发的开发者，突出可见三对话接力、离开电脑不停工与独立验收。
- 审查返工：跨任务保留挂起记录，核对同一 Mission、登记行和对应处置证据，禁止未处置即恢复或结项；恢复 Windows PowerShell 5.1 所需的中文脚本编码；统一启动条件、双语版本、授权边界与实际只读审查要求。

## v0.1.6 · 2026-11-12（公开测试）

- 修复恢复入口将旧任务的 RECOVERY_ACK 误认作团队初始化握手；未完成的新团队握手仍保持阻断。
- 对照事件日志与 CURRENT_TASK / RELAY_STATE，冲突时并列保留证据、清空待恢复任务结论，禁止自动重发旧任务；不修改或补造历史。
- 恢复时自动只读列出同名安装、未知版本及实际检查来源；规则比对 JSON 新增 checked_package_version / checked_package_path，旧 installed_package_version 仅保留为兼容别名，不能据此判断已安装版本。
- 明确人类批准的职责变化、独立验收归属、开发者间交付的发送后让出规则；紧凑当前快照通过索引引用历史。
- 中英文 README、安装指令及首次使用指南更新；现役项目及全局安装不会自动升级。

English notes and validation scope: [v0.1.6 release notes](docs/RELEASE-v0.1.6.md).

## v0.1.5 · 2026-10-25（公开测试）

- 接力离线审查可一次检查已有对话导出范围内的全部发送边界，发现发送后继续查询或等待；检查结果仍不认证原生平台行为，也不能代替真实回唤验证。
- 外参师连接请求由本项目登记的 ID 和工作区生成；登记路径与当前工作区不符时拒绝生成，要求实际读取角色记录和阶段文件并返回原始工具引用。
- 巡检先看现有治理证据，仅在具体缺口影响判断时定向读取角色状态，减少正常情况下的重复查询。
- 保留四角色职责、Single Writer、MCP 只读边界和原有项目历史；现役项目不会自动迁移规则。

## v0.1.4 · 2026-10-16（公开测试）

- 新增先校验再追加的接力事件入口：独占写锁、预期哈希、稳定本地事件去重；非法转换、冲突或损坏历史拒绝写入，不修改历史记录。
- 恢复检查识别已有开发、人工外审替代及具体日志错误；保留当前任务，不因 ACTIVE 标记重建团队，也不由例外字段自动放行。
- 新增原生调用序列离线检查，识别边界发送后的等待/查询；明确原生 wait_threads、游标和零超时查询不等于让出回合。
- 验收增加实现/隔离测试/真实接通/用户验收证据区分，优先核心完整流程；巡检纳入天枢核自身阶段推进待办。
- 安装器增加只读同名版本检查；不清理、覆盖或热更新全局安装。通信批准须核对原始人类来源，保留平台权限边界。
- 真实独立多对话行为回归仍需隔离实测，不用脚本或历史记录冒充新版本通信通过。
- PowerShell 7 与 Windows PowerShell 5.1 完整回归各 20/20 通过；新增使用可靠性场景各 12/12 通过。以上仅为确定性脚本验证。

## v0.1.3 · 2026-10-04（公开测试）

- 修复 DISPATCH 后、ACK 前的证据化 BLOCKED 路径；禁止补造 ACK。
- 新事件格式关联角色线程、目标与任务交付证据，识别跨项目、同线程冒充和证据缺失；旧日志保留并标注缺口。
- 声明任务数、本地证据关联数与真实平台核验分开，不以日志 PASS 自证真实完成。
- 当前身份候选获取、建团队前能力预检、Mission 完成收束、既有项目规则版本/定制差异检查。
- 中英文快速入口与安装指令更新；增加真实行为测试计划，未实测多对话/MCP 继续 MANUAL_REQUIRED。
- Windows PowerShell 5.1 与 PowerShell 7.6.5 完整回归各 19/19 通过；新增可靠性场景 13/13、恢复 8/8、用户路径 11/11 通过；这些是脚本验证，不是真实多对话证明。

See [v0.1.3 release notes](RELEASE-NOTES-v0.1.3.md) for English notes and validation boundaries.

## v0.1.2 · 2026-09-26（公开测试）

- 恢复进度区分已保存摘要、启动核验、已启动项目和当前 TASK，避免反复规划或重复复制摘要。
- 初始化恢复保留并如实显示原 Bootstrap 状态；缺少角色表或已有历史日志时停止并要求恢复原记录，不生成新身份或空历史。
- 通用治理检查增加角色表、工作区身份和四角色完整性检查。
- 角色加载不再被解释为收到 HELLO；两个角色均绑定后才启动握手，收到真实 HELLO 才 ACK。
- 安装包版本更新为 `0.1.2`。脚本检查仍不能证明真实通信或用户授权。
- Windows PowerShell 5.1 与 PowerShell 7.6.5 完整回归各 18/18 通过；恢复专项 8/8 通过；用户路径回归 11/11 通过。

真实多对话通信和 MCP 仍需在用户实际环境验证；本地状态标记不能代替平台记录或用户授权。

See [v0.1.2 release notes](RELEASE-NOTES-v0.1.2.md) for English notes.

## v0.1.1 · 2026-09-23（公开测试）

在 `v0.1.0` 历史版本基础上改进首次使用体验、安装可靠性与证据边界。本版仍处于公开测试阶段，不代表所有 Codex 环境中的多对话通信与 MCP 均已验证。

### 首次使用体验

- 首次调用先确认独立工作区和四角色名称；已有项目先读取进度，避免重复建立司策令或执造者。
- 将内部线程号、命令、模板和哈希操作交给 Codex；普通用户指南只保留需要本人完成的操作。
- 增加只读进度检查，告诉用户当前阶段和下一步；中断后可从已有记录恢复。
- 项目规划提示词带入已确认的信息，减少重复提问。

### 安装与可靠性

- 安装包改为运行文件白名单，拦截本地临时文件或未列入清单的配置。
- 安装前检查同名 Skill，逐文件核对，并记录安装清单与版本来源。
- 修复角色模板与创建检查冲突、角色记录畸形行漏检、复制工作区身份误用。
- 修复已完成 TASK 被重新派发，以及测试运行器可能漏跑测试的情况。

### 证据边界

- 人工填写的授权 JSON 和文件哈希不再自动放行首个 Mission。
- 结构检查与真实平台消息、回唤、MCP 读取分开；尚无可认证接口时显示 `MANUAL_REQUIRED`。
- Windows PowerShell 5.1 与 PowerShell 7.6.5 各有 17/17 个测试文件通过，新增 11/11 个用户路径回归通过。

真实多对话通信、Codex 自动发现和外参师 MCP 仍需新用户环境实测。

详见[完整审查报告](docs/reviews/PROJECT-UX-AUDIT-2026-09-23.md)。

## v0.1.0 · 历史版本（公开测试）

`v0.1.0` 指向原 `v0.1.0-beta.1` 同一份历史代码（提交 `9199ddf`），不是把今天的修复倒填进旧版。原 Beta 标签及发行版保留不变。

- 首次使用工作区确认、项目启动摘要及治理文件初始化。
- 外参师、天枢核、司策令、执造者四角色边界与 Team-First Bootstrap。
- `SEND → YIELD → WAKE → ACT` 事件驱动接力与禁止轮询规则。
- Windows 安装脚本、中文首次使用与失败恢复指南、GitHub Issues 反馈模板。

当时完成过隔离环境中的两组真实 HELLO/ACK 验证；陌生用户首次使用、外参师实际 MCP 连接、完整开发接力和长期恢复仍待验证。历史安装包不会因新增 `v0.1.0` 标签而获得后续版本的修复。
