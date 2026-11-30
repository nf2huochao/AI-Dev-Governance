# 外参师独立审查接入指南（可选，不阻断启动）

外参师（External Advisor）负责从开发接力链之外提供第二视角，在关键阶段、连续返工或重大架构分歧时独立读取真实工程证据。

**V0.1.7 起，外参师不再作为三对话团队启动的强制前置门槛。** 你可以先直接用「天枢核 + 司策令 + 执造者」三个可见 Codex 对话把项目跑起来，需要外部交叉审查时再按下面任意一种方式接入。

## 推荐方式：本地跨工具只读审查（无需 MCP）

如果你本机安装了另一款 AI 命令行工具（例如 **Claude Code CLI** 或 **Gemini CLI**），用不同模型互相审查代码最直接、门槛最低，且**不需要配置任何 MCP**：

1. 先在所用工具的实际权限设置中限制项目访问为只读，禁用写文件和任意命令执行权限，并确认作用范围为批准的项目。仅凭提示词中的“不修改文件”不能建立只读权限。
2. 若无法核实实际只读权限，由项目团队准备经用户批准可共享的差异、任务合同、测试结果及相关证据，脱敏后交给独立顾问阅读，不开放正式工作区。审查材料缺失时明确结论的覆盖范围；本地工具也可能将上下文发送给服务提供方，按用户批准范围共享。
3. 审查结果整理为 `ADVISORY`（Claim / Evidence / Counter Evidence / Root Cause / Advisory）交回天枢核或 Human Governor 决策。

## 可选方式：通过 MCP 连接外部只读顾问

如果你希望使用网页端或远程外参师通过 MCP 读取本地工程证据：

1. MCP 仅供外参师独立审查，**不用于**三个 Codex 角色之间的日常通信。
2. 先让天枢核运行 `scripts/get-advisor-connection-request.ps1 -ProjectPath <workspace>`，生成包含精确 `PROJECT_ID` 和 `PROJECT_PATH` 的核验文字。
3. 外参师通过只读连接实际读取本项目的 `.ai-governance/ROLE-MAP.md` 和 `.ai-governance/CURRENT_PHASE.md` 并返回原始工具引用；若路径不符则报告 `MCP_TARGET_MISMATCH` 并停止读取。
4. 不要在聊天、Git 或公开反馈里粘贴 Token、API Key、Cookie 或密码。

## 给 Codex 的辅助说明

- `scripts/check-startup-readiness.ps1` 中 `-McpEvidencePath` 已改为可选参数；未配置外部审查证据时不会阻断团队启动。
- `scripts/check-mcp-target.ps1` 只做路径结构比对，不能代替真实读取证据。
