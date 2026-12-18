# Local fixtures exercise the real writer and read-only checker, never real approvals.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$s="$root/scripts"
$p=(New-Item -ItemType Directory -Path "$root/.test-artifacts/general-$([guid]::NewGuid())").FullName
function Save($name,$value) { [IO.File]::WriteAllText("$p/$name",$value,[Text.UTF8Encoding]::new($false)) }
function Reject([scriptblock]$case,$errorCode) {
    $before=(Get-FileHash $log).Hash
    try { & $case } catch {
        if ($_.Exception.Message -notmatch $errorCode -or (Get-FileHash $log).Hash -ne $before) { throw }
        return
    }
    throw "Missing rejection: $errorCode"
}
$null=& "$s/init-governance.ps1" -ProjectPath $p -ProjectId work
$log="$p/.ai-governance/RELAY_EVENTS.jsonl"
$map=[IO.File]::ReadAllText("$p/.ai-governance/ROLE-MAP.md")
foreach ($role in 'CORE_ARCHITECT','MISSION_PLANNER','BUILD_EXECUTOR') {
    $mode=if ($role -eq 'CORE_ARCHITECT') {'CURRENT_CONTEXT | REUSE_CURRENT'} else {'CREATED_THREAD | ENSURE'}
    $map=$map -replace "(?m)^\| $role \|.*$", "| $role | $role | $mode | t-$role | t-$role | BOUND |"
}
Save '.ai-governance/ROLE-MAP.md' $map
$rules=@(
    @{id='source';method='SOURCE_EXCERPT';source_ref='source';expected='annual review';source_url='https://example.org/report';as_of='2020-01-01';evidence_ref='memo'}
    @{id='copy';method='COPY_RULES';source_ref='spec';expected='describe only supported features';required=@('USB-C');forbidden=@('waterproof');evidence_ref='copy'}
    @{id='size';method='SCALE_INTEGER';source_ref='input';field='size';factor=10;unit='bytes';assumption='ten downloads';expected='120 bytes';evidence_ref='size'}
)
Save source 'annual review'
Save spec 'USB-C'
Save input '{"size":12}'
Save memo 'annual review https://example.org/report 2020-01-01'
Save copy 'USB-C'
Save size '120 bytes'
function Draft {
    Save rules ($rules|ConvertTo-Json -Compress)
    & "$s/check-work-draft.ps1" -ProjectPath $p -RulesRef rules | ConvertFrom-Json
}
$rules[2].factor=20
Reject { Draft } 'WORK_CALCULATION_MISMATCH'
$rules[2].factor=10
Save memo 'annual review'
Reject { Draft } 'WORK_CITATION_MISSING'
Save memo 'annual review https://example.org/report 2020-01-01'
Save source 'other'
Reject { Draft } 'WORK_SOURCE_MISMATCH'
Save source 'annual review'
Save size '120 KB'
Reject { Draft } 'WORK_OUTPUT_OR_UNIT_MISMATCH'
Save size '120 bytes'
Save copy 'USB-C Waterproof'
Reject { Draft } 'WORK_PROHIBITED_CLAIM'
Save copy 'USB-C'
$ok=Draft
if ($ok.checked -ne 3 -or $ok.may_publish -or $ok.user_accepted -or $ok.independent_review -or (Get-Item $log).Length) {throw 'Draft crossed authority boundary'}
$head="PROJECT_ID: work`nTASK_ID: T1`nOutcome ID: PRODUCT`n"
$l='ISOLATED_TESTED'
Save contract ($head+"Required Delivery Level: $l`nAcceptance Criteria: memo, copy, size`nStop Condition: draft only`nReview Mode: PER_CRITERION`nRequirement Ref: requirement`nCriteria JSON: "+($rules|ConvertTo-Json -Compress))
Save requirement 'Fixture: prepare a draft, never distribute'
Save hand ($head+"Observed Result: local files`nAchieved Delivery Level: $l`nBuild Ref: draft-1")
Save review ($head+"Required Delivery Level: $l`nAchieved Delivery Level: $l`nDecision: PASS`nCore End-to-End Evidence: manifest")
$checks=@(foreach ($r in $rules) {
    @{id=$r.id;evidence_ref=$r.evidence_ref;observation=$r.expected;reason='fixture';verdict='PASS';counter_check='compare pinned input';counter_result='CLEAR'}
})
Save manifest (@{project_id='work';task_id='T1';execution_id='E1';outcome_id='PRODUCT';handoff_event_id='HANDOFF';reviewer_thread_id='t-MISSION_PLANNER';build_ref='draft-1';checks=$checks}|ConvertTo-Json -Depth 5)
function Emit($state) {
    $e=@{event=$state;status=$state;event_id=$state;schema_version=2;actor='mission-planner';thread_id='t-MISSION_PLANNER';project_id='work';task_id='T1';mission_id='M1';execution_id='E1';evidence_ref='contract'}
    if ($state -in 'ACK','WORKING','HANDOFF') { $e.actor='build-executor';$e.thread_id='t-BUILD_EXECUTOR' }
    if ($state -eq 'DISPATCH') { $e.contract_ref='contract';$e.outcome_id='PRODUCT';$e.required_delivery_level=$l;$e.target_thread_id=$e.target_handle='t-BUILD_EXECUTOR' }
    if ($state -eq 'HANDOFF') { $e.handoff_ref='hand';$e.target_thread_id=$e.target_handle='t-MISSION_PLANNER' }
    if ($state -in 'REVIEW','PASS') { $e.review_ref='review' }
    Save event ($e|ConvertTo-Json)
    $null=& "$s/add-relay-event.ps1" -ProjectPath $p -EventPath "$p/event" -ExpectedLogHash (Get-FileHash $log).Hash
}
foreach ($state in 'DISPATCH','ACK','WORKING','HANDOFF') { Emit $state }
Save input '{"size":11}'
Reject { Emit REVIEW } 'QUALITY_EVIDENCE_CHANGED'
Save input '{"size":12}'
Save copy 'waterproof USB-C'
Reject { Emit REVIEW } 'WORK_PROHIBITED_CLAIM'
Save copy 'USB-C'
Emit REVIEW
Save memo 'changed'
Reject { Emit PASS } 'QUALITY_EVIDENCE_CHANGED'
Save memo 'annual review https://example.org/report 2020-01-01'
Emit PASS
$replay=& "$s/check-relay.ps1" -ProjectPath $p
if ($replay -notmatch 'criterion_reviewed_tasks=1') { throw 'Missing replay' }
Write-Output 'General work: three methods, eight rejections and relay replay passed. Local fixtures only.'
