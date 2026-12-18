[简体中文](README.md)　·　**English**　·　After installation, type `$AIDG`

# AI Dev Governance · AI开发治理局

**If you don't read code, how can you tell whether the software AI built does what you asked?**

AI Dev Governance is an open-source Skill for Codex that helps you oversee AI software development. Describe the problem in your own words. The Skill helps you agree on **what to try and what you should see when it works**.

You can follow and interrupt three separate AI chats. One keeps track of your goal, one writes the code, and the third checks the result against your requirements. The reviewer sends failed work back for corrections and flags anything it could not verify. **You can see what is ready to try, what is unfinished and what needs your decision without reading the code.**

![Four collaborators in a mountain workshop, responsible for direction, planning, implementation and outside review](docs/images/v1/atelier.webp)

[**v1.1.0 Public Beta**](https://github.com/nf2huochao/AI-DG/releases/tag/v1.1.0) · [Download runtime ZIP](https://github.com/nf2huochao/AI-DG/releases/download/v1.1.0/ai-dev-governance-v1.1.0.zip) · [First use in Chinese](docs/FIRST-USE-ONBOARDING.zh-CN.md) · [Changelog](CHANGELOG.md) · [Issues](https://github.com/nf2huochao/AI-DG/issues) · [Apache-2.0](LICENSE)

## You make the decisions. The team checks the results.

| Your question | How the Skill helps |
| --- | --- |
| I have an idea. How do I explain it? | Built-in Prompt Pioneer (PP) asks one important question at a time to clarify the goal, exclusions and acceptance criteria |
| The tests passed. What should I check? | A separate reviewer checks actual steps, results and failures, then tells you what still needs a hands-on trial |
| Why has the project drifted after a few days? | The team compares the work with your approved goal and later changes. You can pause or redirect it |
| What if approval is needed while I am away? | The team lists pending decisions and moves to independent work that you already authorized, if available |
| Do I need to start over in a new chat? | The team recovers prior decisions and the last handoff from project records, resolving discrepancies before resuming |

### What does a requirement you can test look like?

“Add a Save button” describes a feature. **“Write a note, click Save, close the app and reopen it. The text should still be there”** describes the result you need.

Seeing the button leaves the key question open. The reviewer needs to check the text after reopening the app. If the team cannot open the app in its environment, it should mark that step as unverified and tell you how to try it yourself.

**New in v1.1.0 · [Check each requirement](protocols/review-protocol.md)**. Ask “Show me what came back after reopening.” For a critical task the planner records the expected result before work starts, then checks the actual output for this build. Missing results, a different build, or an exact text mismatch block acceptance. You still decide whether the product fits your needs.

## Install and try it

Testing focuses on Windows. Team mode requires Codex to support visible independent conversations, verifiable identities, messaging and wakeups. Prompt writing alone does not require these capabilities. Both the External Advisor and MCP are optional.

### 1. Paste this into Codex to install

```text
Install AI Dev Governance (AIDG) from tag v1.1.0 at https://github.com/nf2huochao/AI-DG using scripts/install-local-skill.ps1. Check for both AIDG and the old name ai-dev-governance. If found, stop and explain its location and backup options. Do not overwrite it or migrate any projects. Tell me how to invoke it in a new chat.
```

In a new Codex chat, type **`$AIDG`** in uppercase and select **AI开发治理局**. If it does not appear, restart Codex and check for duplicate installations. For an existing project, compare policies at a task boundary. Installing the Skill does not upgrade a running team.

<details>
<summary>Manual installation with Windows PowerShell and Git</summary>

```powershell
$src = Join-Path $env:TEMP ("ai-dev-governance-" + [guid]::NewGuid())
git clone --depth 1 --branch v1.1.0 https://github.com/nf2huochao/AI-DG.git $src
if ($LASTEXITCODE -ne 0) { throw "GitHub download failed" }
powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $src "scripts\install-local-skill.ps1")
```

The installer copies only the runtime manifest into `.agents/skills/AIDG` under your home directory. It stops if another installation with the same name exists. Without Git, download the runtime ZIP above, extract it and ask Codex to run `scripts/install-local-skill.ps1` from the folder containing `SKILL.md`.

</details>

### 2. Choose how to start

**Still exploring? Get a standalone prompt.** Send this in a new chat.

```text
$AIDG I want a simple app for jotting down notes. Help me write a prompt I can take into a fresh chat. Do not start development.
```

PP reads the material you already have and asks one important question at a time. You can say “skip,” “you decide,” “change only how saving works” or “generate now.” Once the brief is clear, PP checks its understanding and gives you a self-contained prompt. “Generate now” skips confirmation. Delivery ends there, without creating a team or running the task.

**Ready to build? Start a team.** Open your own project folder in Codex and send this request.

```text
$AIDG Set up a team with the default role names. Build a local notes app. After I type, click Save, close the app and reopen it, the text should still be there. Use test notes only. Do not upload anything. Verify communication first, then show me the Project Startup Summary.
```

### 3. Confirm the boundaries and decide when to start

The original chat remains the sole Core Architect. Once you agree on the workspace, names and scope of authority, only two new chats are needed. The team verifies actual delivery, replies and wakeups on both links before drafting the Project Startup Summary. It reuses known answers. You may also plan in another chat and bring the approved summary back once.

After checking the goal, exclusions and acceptance criteria, you can say “I approve this summary. Start work within the agreed scope.” Generating a prompt, approving the brief and authorizing work are separate decisions. You can express them in one message without approving each role again.

## How the four roles work together

![The architect sets the goal, the planner assigns and reviews work, the executor returns results and an optional advisor checks evidence](docs/images/v1/relay-en.svg)

| Role | Responsibility | A useful question |
| --- | --- | --- |
| [Core Architect](roles/core-architect.md) · 天枢核 | Oversees direction, phases, architecture and escalations | “Is this feature still within the first version I approved?” |
| [Mission Planner](roles/mission-planner.md) · 司策令 | Defines tasks and acceptance criteria, then independently reviews delivery | “Was the note still there after reopening the app? What remains unverified?” |
| [Build Executor](roles/build-executor.md) · 执造者 | Changes application code and supplies tests, commits and failure evidence | “Can you give the planner the steps to reproduce a lost note?” |
| [External Advisor](roles/external-advisor.md) · 外参师 | Examines original evidence during disputes, repeated rework or important decisions | “What evidence could overturn this conclusion?” |

You retain authority over direction and high-risk actions. The executor is the only regular writer of application code and cannot approve its own work. The advisor stays out of routine dispatch. You may use Claude Code or Gemini CLI with verified read-only permissions, or connect an advisor through MCP. Third-party tools may send content to their providers. Check your sharing boundaries first. See the [advisor guide in Chinese](docs/MCP-EXTERNAL-ADVISOR-SETUP.zh-CN.md).

### Can work continue while a change is under review?

**Preview on the main branch. The v1.1.0 package does not include this feature.** Once an import change is ready for review, an idle worker can take on an independent export change. If the import change needs a fix, its original author gets priority. The planner reviews each batch and the lead executor merges and retests the changes.

[Parallel work across tasks](protocols/rolling-work.md) is off by default. You can authorize it for one task or explicitly allow reuse within this project, with a worker limit, model and reasoning effort. No extra workers are assigned without independent work. Actual dispatch and wake-up depend on the host platform.

## Can I use AIDG for work beyond coding?

**Main branch preview for v1.2.0.** The v1.1.0 download and installation commands above do not include this feature. With the source on main, give `$AIDG` your materials and describe what to check.

| Work | Example request | What still needs judgment |
| --- | --- | --- |
| Market research | “Compare the quote, URL and access date in my report with the saved source.” | Source credibility and missing counterexamples |
| Product copy | “Check the spec sheet. Include USB-C and flag any mention of waterproofing. Draft only.” | Misleading claims and suitability for publication |
| Quantity estimates | “Recompute total bytes for 1,000 complete downloads of a 144,265-byte package.” | Whether the volume is realistic and retries matter |

Draft checks need no team. In a formal review, the reviewer can trace each result to the source used for that delivery. A check cannot authorize publication or establish user acceptance. See [general work checks](protocols/general-work.md).

### How a task ends

The planner defines scope, required evidence and a stopping condition. The executor acknowledges receipt, works independently and hands over changes and observed results. The planner checks the evidence and chooses **pass, rework, block or escalate**. When the goal is met, the architect reviews the phase requirements. Passing one task does not establish product readiness.

After a handoff the sender yields until an actual message or scheduling event wakes it. Scheduled checks require platform support. Work can pause if the client stops running, wakeups fail, the budget runs out or no independent task remains.

## Which results need another look after a change?

![Switching to autosave calls for testing whether text survives a restart. Font settings can proceed separately](docs/images/v1/memory-en.svg)

Later you ask to close the app without clicking Save and still get your text back. The original test covered a manual save. Now the team must also try **closing the app without pressing Save**. The earlier result stays on record, and unrelated work can continue.

Project memory records the source of each decision, the reasons for changes and the tasks that depend on it. When a source changes, the team can identify linked work for review. Older tasks without recorded links need manual inspection. Lessons can be reused in the current project only after independent review and your confirmation.

Ask “Why did we decide this, and what would a change affect?” or “Stop using this lesson for now.” The team checks the source and distinguishes a pause from retiring a rule. Replaced acceptance files require verification against the original. Older untracked work still needs manual review.

| Situation | What the team does |
| --- | --- |
| Access to real data awaits approval | Park the affected task in the pending approvals list. Continue authorized, independent tasks in the same mission that do not conflict over files |
| You return after several days | Say “Read the existing records and resume from the last handoff.” Check identities, approvals, progress and evidence before resuming |
| Chat history and the project snapshot disagree | Keep both records and verify the last real handoff before repeating anything |
| Only one requirement changes | Say “Change only this item and show me what it affects.” Preserve the other decisions |

<details>
<summary>Project records and technical protocols</summary>

The project’s `.ai-governance/` folder holds the startup brief, current goal and stopping conditions in `CURRENT_MISSION.md`, sources in `PROJECT-MEMORY.jsonl`, handoffs in `RELAY_EVENTS.jsonl` and pending decisions in `PENDING-HUMAN-APPROVALS.md`. Keep these project files private.

[Team-first startup](references/BOOTSTRAP-RUNBOOK.md) (`TEAM_FIRST_BOOTSTRAP`) · [Prompt Pioneer](references/PROMPT-PIONEER.md) · [Project memory](protocols/project-memory.md) · [Relay](protocols/relay-protocol.md) · [Review](protocols/review-protocol.md) · [Watchdog](protocols/watchdog.md) · [Escalation](protocols/escalation-protocol.md)

</details>

## Limitations and common questions

**What if I only have one chat?** You can still use PP. Missing team capabilities produce a `CAPABILITY GAP`. A subagent, a log entry or a successful send cannot prove that a peer conversation received and acted on a message. Installation cannot add missing platform tools.

**Which actions need approval?** Production changes, writes to real business data, use of real credentials, payments, irreversible actions, public releases and changes to frozen architecture require explicit approval. Written rules cannot enforce technical isolation on their own.

**What do the tests prove?** External validation continues (`EXTERNAL_VALIDATION_IN_PROGRESS`). Scripts check structures, references and state transitions. Actual cross-chat wakeups, connected services, human authorization and business outcomes require their own evidence. See the [validation checklist](docs/REAL-BEHAVIOR-VALIDATION.md) and [recovery guide in Chinese](docs/FAILURE-RECOVERY.zh-CN.md).

## Version history

| Version | Main changes |
| --- | --- |
| [v1.1.0](https://github.com/nf2huochao/AI-DG/releases/tag/v1.1.0) | Per-criterion evidence, build and handoff checks, and counterexamples |
| [v1.0.1](https://github.com/nf2huochao/AI-DG/releases/tag/v1.0.1) | Per-input rechecks, evidence changes, binding history and memory trace |
| [v1.0.0](https://github.com/nf2huochao/AI-DG/releases/tag/v1.0.0) | Built-in PP, project memory, change tracking and outcome review |
| [v0.1.7](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.7) | Optional advisor and the ability to park pending approvals |
| [v0.1.6](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.6) | Recovery fixes, snapshot reconciliation and installation checks |
| [v0.1.5](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.5) | Polling audits and checks on the advisor’s target project |
| [v0.1.4](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.4) | Validation before recording events and distinct levels of delivery evidence |
| [v0.1.3](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.3) | Thread identity, linked evidence and stopping rules |
| [v0.1.2](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.2) | Safer role creation retries and history recovery |
| [v0.1.1](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.1) | Better first-use guidance, installation and evidence boundaries |
| [v0.1.0](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.0) | First public beta series with four-role collaboration |
| [v0.1.0-beta.1](https://github.com/nf2huochao/AI-DG/releases/tag/v0.1.0-beta.1) | Initial public beta package |

[Full changelog](CHANGELOG.md) · [All releases](https://github.com/nf2huochao/AI-DG/releases) · [Report an issue](https://github.com/nf2huochao/AI-DG/issues/new/choose)

Include the version, reproduction steps and redacted screenshots. Keep credentials, customer information, private code, raw conversations and full logs out of public issues.
