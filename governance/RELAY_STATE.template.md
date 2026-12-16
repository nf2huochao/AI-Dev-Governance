# Relay State

- Current Mission: `{{MISSION_ID}}`
- Current Task: `{{TASK_ID}}`
- Current Owner: `{{CURRENT_OWNER}}`
- Current Status: `{{DISPATCH | ACK | WORKING | HANDOFF | REVIEW | PASS | REWORK | BLOCKED | ESCALATE}}`
- Last Handoff: `{{LAST_HANDOFF}}`
- Evidence Reference: `{{LATEST_NATIVE_HANDOFF_OR_REVIEW_REFERENCE}}`
- Log Coverage / Gaps: `{{LAST_RECORDED_TASK_AND_KNOWN_GAPS}}`
- Review Owner: `{{INDEPENDENT_REVIEWER_OR_PENDING}}`
- Next Expected Action: `{{NEXT_EXPECTED_ACTION}}`
- Last Updated: `{{LAST_UPDATED}}`

## Recovery rule

This file is a snapshot, not a replacement for the real relay conversation. On recovery, load the role Prompt, current Mission, current Task Contract, latest events and latest Commit before continuing.

Keep one current snapshot. Link earlier decisions/reviews through the existing project index instead of appending competing "latest" summaries here. Preserve original evidence and historical files. If this snapshot disagrees with the event log, record the gap and reconcile against native handoffs; do not choose a task by its number, silently resend it, or fabricate historical events. Report the user-visible core outcome and remaining acceptance blocker, not just local test counts.

## Optional rolling work

Optional WORK_LINE recovery: replay the same log with check-relay.ps1 -RollingStatus. Reconcile reserved sends, file owners, pending reviews, unblocked work and idle workers before any refill. A snapshot grants no authority.
