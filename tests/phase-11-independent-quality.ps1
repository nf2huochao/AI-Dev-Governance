# The file store runs in separate processes. Relay identities are local test fixtures only.
$ErrorActionPreference='Stop'
$timer=[Diagnostics.Stopwatch]::StartNew()
$root=Split-Path -Parent $PSScriptRoot
$scripts=Join-Path $root 'scripts'
$p=Join-Path $root ('.test-artifacts/quality-'+[guid]::NewGuid().ToString('N'))
$g=Join-Path $p '.ai-governance'
$log=Join-Path $g 'RELAY_EVENTS.jsonl'
$shell=(Get-Process -Id $PID).Path
$checks=0
$task='T1'
$level='ISOLATED_TESTED'
function Save($name,$value) { [IO.File]::WriteAllText((Join-Path $p $name),$value,[Text.UTF8Encoding]::new($false)) }
function Verify($ok,$reason) { if (!$ok) { throw $reason } }
function Submit($state,$ref='',$suffix='',[switch]$Preview,[switch]$Self) {
    $executor=$Self -or $state -in @('ACK','WORKING','HANDOFF')
    $e=[ordered]@{schema_version=2;project_id='sample';mission_id='M1';task_id=$task;execution_id="run-$task"
        event=$state;status=$state;event_id="$state$suffix";evidence_ref="$task.md"
        actor=$(if($executor){'build-executor'}else{'mission-planner'});thread_id=$(if($executor){'te'}else{'tp'})}
    if ($state -eq 'DISPATCH') {
        $e.contract_ref="$task.md"; $e.outcome_id='SAVE';$e.required_delivery_level=$level
        $e.target_thread_id=$e.target_handle='te'
    }
    if ($state -eq 'HANDOFF') { $e.handoff_ref=$ref;$e.target_thread_id=$e.target_handle='tp' }
    if ($state -in 'REVIEW','PASS','REWORK') { $e.review_ref=$ref }
    Save 'event.json' ($e|ConvertTo-Json -Compress)
    $null=& "$scripts/add-relay-event.ps1" -ProjectPath $p -EventPath "$p/event.json" -ExpectedLogHash (Get-FileHash $log).Hash -CheckOnly:$Preview
}
function Reject([scriptblock]$case,$match) {
    $hash=(Get-FileHash $log).Hash
    try { & $case } catch {
        if ($_.Exception.Message -notmatch $match) { throw }
        Verify ((Get-FileHash $log).Hash -eq $hash) 'Rejected record changed log'
        $script:checks++
        Write-Output "Rejected $match"
        return
    }
    throw "False acceptance: $match"
}
$null=New-Item -ItemType Directory -Path $p
Write-Output "Local test data: $p"
$null=& "$scripts/init-governance.ps1" -ProjectPath $p -ProjectId sample
$map=[IO.File]::ReadAllText("$g/ROLE-MAP.md")
foreach ($id in 'CORE_ARCHITECT','MISSION_PLANNER','BUILD_EXECUTOR') {
    $thread=@{CORE_ARCHITECT='tc';MISSION_PLANNER='tp';BUILD_EXECUTOR='te'}[$id]
    $mode=if ($id -eq 'CORE_ARCHITECT') {'CURRENT_CONTEXT | REUSE_CURRENT'} else {'CREATED_THREAD | ENSURE'}
    $map=$map -replace "(?m)^\| $id \|.*$", "| $id | $id | $mode | $thread | $thread | BOUND |"
}
Save '.ai-governance/ROLE-MAP.md' $map
# Only the first invocation receives the random input.
$note='note-'+[guid]::NewGuid().ToString('N')
Save 'notes.ps1' @"
param([string]`$folder,[string]`$value)
`$file=Join-Path `$folder 'saved.txt'
if (`$value) {
    if ((Split-Path -Leaf `$folder) -eq 'fixed') { [IO.File]::WriteAllText(`$file,`$value) }
    `$value
} elseif (Test-Path -LiteralPath `$file) { [IO.File]::ReadAllText(`$file) }
else { 'MISSING' }
"@
foreach ($build in 'volatile','fixed') {
    $dir=New-Item -ItemType Directory -Path "$p/$build"
    $immediate=& $shell -NoProfile -ExecutionPolicy Bypass -File "$p/notes.ps1" $dir.FullName $note
    Verify ($LASTEXITCODE -eq 0 -and $immediate -ceq $note) 'Same-process read failed'
    $reopen=& $shell -NoProfile -ExecutionPolicy Bypass -File "$p/notes.ps1" $dir.FullName
    Verify ($LASTEXITCODE -eq 0 -and (($build -eq 'fixed') -eq ($reopen -ceq $note))) 'Broken storage control'
    Save "$build-first.txt" $immediate
    Save "$build-reopen.txt" $reopen
    Write-Output "$build immediate=True reopened=$($reopen -ceq $note)"
}
$head="PROJECT_ID: sample`nTASK_ID: T1`nOutcome ID: SAVE`n"
Save 'requirement.md' 'Show the note immediately and recover it after closing without a save click.'
$rules=@(@{id='NOW';method='EXACT_TEXT';expected=$note},@{id='REOPEN';method='EXACT_TEXT';expected=$note})
$contract=$head+"Required Delivery Level: ISOLATED_TESTED`nAcceptance Criteria: immediate and reopened text match`nStop Condition: one restart`nReview Mode: PER_CRITERION`nRequirement Ref: requirement.md`nCriteria JSON: "+($rules|ConvertTo-Json -Compress)
Save "$task.md" $contract
foreach ($state in 'DISPATCH','ACK','WORKING') { Submit $state }
$hand=$head+"Observed Result: text shown`nAchieved Delivery Level: ISOLATED_TESTED`nBuild Ref: "
Save 'h1.md' ($hand+'volatile')
Submit 'HANDOFF' 'h1.md'
$pass=$head+"Required Delivery Level: ISOLATED_TESTED`nAchieved Delivery Level: ISOLATED_TESTED`nDecision: PASS`nCore End-to-End Evidence: report.json"
Save 'review.md' $pass
function Report($build,$handoff) {
    $rows=@(foreach ($item in 'NOW','REOPEN') {
        $file=if ($item -eq 'NOW') { "$build-first.txt" } else { "$build-reopen.txt" }
        @{id=$item;evidence_ref=$file;observation=[IO.File]::ReadAllText("$p/$file");verdict='PASS'
          counter_check='Compare the exact input, including a fresh process for REOPEN';counter_result='CLEAR'}
    })
    @{project_id='sample';task_id=$task;execution_id="run-$task";outcome_id='SAVE';handoff_event_id=$handoff
      reviewer_thread_id='tp';build_ref=$build;checks=$rows}
}
function StoreReport($report) { Save 'report.json' ($report|ConvertTo-Json -Compress -Depth 5) }
StoreReport (Report 'volatile' 'HANDOFF')
Reject { Submit 'REVIEW' 'review.md' -Preview } 'QUALITY_EXPECTED_MISMATCH'
Save 'negative.md' ($head+'Decision: REWORK')
Submit 'REVIEW' 'negative.md'
Submit 'REWORK' 'negative.md'
Submit 'WORKING' '' '-2'
Save 'h2.md' ($hand+'fixed')
Submit 'HANDOFF' 'h2.md' '-2'
function Positive { Submit 'REVIEW' 'review.md' '-2' -Preview }
foreach ($key in 'project_id','task_id','execution_id','outcome_id','build_ref','handoff_event_id','reviewer_thread_id') {
    $report=Report 'fixed' 'HANDOFF-2'
    $report[$key]='wrong'
    StoreReport $report
    Reject { Positive } "QUALITY_CONTEXT_MISMATCH: $key"
}
foreach ($case in 'missing','duplicate','counter','unverified','absent','empty','conflict','reused','wrong-text') {
    $report=Report 'fixed' 'HANDOFF-2'
    $row=$report.checks[1]
    switch($case) {
        'missing' { $report.checks=@($report.checks[0]);$expected='QUALITY_COVERAGE' }
        'duplicate' { $row.id='NOW';$expected='QUALITY_COVERAGE' }
        'counter' { $row.counter_result='OPEN';$expected='QUALITY_UNRESOLVED' }
        'unverified' { $row.verdict='UNKNOWN';$expected='QUALITY_UNRESOLVED' }
        'absent' { $row.evidence_ref='not-present';$expected='EVIDENCE_NOT_FOUND' }
        'empty' { Save 'blank.txt' '  ';$row.evidence_ref='blank.txt';$expected='QUALITY_EMPTY' }
        'conflict' { $report.unresolved=@('Approved request and contract differ');$expected='QUALITY_UNRESOLVED' }
        'reused' { $row.evidence_ref='fixed-first.txt';$expected='QUALITY_REUSED_OUTPUT' }
        'wrong-text' { $row.evidence_ref='volatile-reopen.txt';$expected='QUALITY_EXPECTED_MISMATCH' }
    }
    StoreReport $report
    Reject { Positive } $expected
}
StoreReport (Report 'fixed' 'HANDOFF-2')
Reject { Submit 'REVIEW' 'review.md' '-2' -Self -Preview } 'Invalid actor'
$original=[IO.File]::ReadAllText("$p/requirement.md")
Save 'requirement.md' 'button visible'
Reject { Positive } 'QUALITY_EVIDENCE_CHANGED'
Save 'requirement.md' $original
Positive
Submit 'REVIEW' 'review.md' '-2'
Save 'other.md' $pass
Reject { Submit 'PASS' 'other.md' -Preview } 'QUALITY_REVIEW_MISMATCH'
Save 'fixed-reopen.txt' 'different'
Reject { Submit 'PASS' 'review.md' -Preview } 'QUALITY_EXPECTED_MISMATCH|QUALITY_EVIDENCE_CHANGED'
Save 'fixed-reopen.txt' $note
Submit 'PASS' 'review.md'
$result=& "$scripts/check-relay.ps1" -ProjectPath $p
Verify ($result -match 'criterion_reviewed_tasks=1' -and $result -match 'platform_attestation=false') 'Coverage summary missing'
# Source interpretation and subjective approval must remain distinct.
$task='T2'
$level='USER_ACCEPTED'
$base=$contract.Replace('T1','T2').Replace('ISOLATED_TESTED',$level)
Save 'T2.md' $base
Reject { Submit 'DISPATCH' '' '-feedback' -Preview } 'QUALITY_USER_EVIDENCE_REQUIRED'
$rules[0].method='REVIEW'
$rules[1].method='USER'
Save 'T2.md' (($base -split 'Criteria JSON:')[0]+'Criteria JSON: '+($rules|ConvertTo-Json -Compress))
foreach ($state in 'DISPATCH','ACK','WORKING') { Submit $state '' '-feedback' }
Save 'f2.md' ($hand.Replace('T1','T2').Replace('ISOLATED_TESTED',$level)+'fixed')
Submit 'HANDOFF' 'f2.md' '-feedback'
Save 'r2.md' ($pass.Replace('T1','T2').Replace('ISOLATED_TESTED',$level).Replace('report.json','feedback.json'))
$feedback=Report 'fixed' 'HANDOFF-feedback'
function FeedbackPreview {
    Save 'feedback.json' ($feedback | ConvertTo-Json -Depth 5)
    Submit 'REVIEW' 'r2.md' '-feedback' -Preview
}
Reject { FeedbackPreview } 'QUALITY_REASON_REQUIRED'
foreach ($item in $feedback.checks) { $item.reason='Fixture rubric checked against example input' }
Reject { FeedbackPreview } 'QUALITY_USER_EVIDENCE_REQUIRED'
$feedback.checks[1].feedback_ref='response.txt'
Save 'response.txt' 'Synthetic feedback fixture only; no actual user acceptance'
FeedbackPreview
Write-Output "Quality regression passed: $checks negative checks, 1 corrected task, $($timer.ElapsedMilliseconds) ms. No platform or human attestation."
