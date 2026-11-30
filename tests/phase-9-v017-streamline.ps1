$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$run = Join-Path $root ('.test-artifacts/v017-streamline-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run | Out-Null
$shell = (Get-Process -Id $PID).Path
$failed = New-Object 'System.Collections.Generic.List[string]'
$passed = 0

function W($p, $s) { [IO.File]::WriteAllText($p, $s, [Text.UTF8Encoding]::new($false)) }
function Assert($v, $m) { if (-not $v) { throw $m } }
function Case($n, [scriptblock]$b) {
    try { & $b; $script:passed++; Write-Output "PASS $n" }
    catch { $script:failed.Add("$n : $($_.Exception.Message)"); Write-Output "FAIL $n : $($_.Exception.Message)" }
}
function Run($name, [string[]]$a) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $o = & $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root "scripts/$name") @a 2>&1 | Out-String
        [pscustomobject]@{ Code = $LASTEXITCODE; Text = $o }
    } finally { $ErrorActionPreference = $old }
}

try {
    $project = Join-Path $run 'demo'
    New-Item -ItemType Directory -Path $project | Out-Null

    Case 'init-governance creates PENDING-HUMAN-APPROVALS.md automatically' {
        $r = Run 'init-governance.ps1' @('-ProjectPath', $project, '-ProjectId', 'streamline-demo', '-ProjectName', 'Streamline Demo')
        Assert ($r.Code -eq 0) $r.Text
        $pending = Join-Path $project '.ai-governance/PENDING-HUMAN-APPROVALS.md'
        Assert (Test-Path -LiteralPath $pending -PathType Leaf) 'PENDING-HUMAN-APPROVALS.md was not created'
        $text = [IO.File]::ReadAllText($pending, [Text.Encoding]::UTF8)
        Assert ($text -match 'streamline-demo') 'PENDING-HUMAN-APPROVALS.md missing project identity'
    }

    $g = Join-Path $project '.ai-governance'
    $mapPath = Join-Path $g 'ROLE-MAP.md'
    $map = [IO.File]::ReadAllText($mapPath, [Text.Encoding]::UTF8)
    foreach ($id in @('CORE_ARCHITECT', 'MISSION_PLANNER', 'BUILD_EXECUTOR')) {
        $thread = @{ CORE_ARCHITECT = 'tc'; MISSION_PLANNER = 'tp'; BUILD_EXECUTOR = 'te' }[$id]
        $mode = if ($id -eq 'CORE_ARCHITECT') { 'CURRENT_CONTEXT | REUSE_CURRENT' } else { 'CREATED_THREAD | ENSURE' }
        $map = $map -replace "(?m)^\| $id \|.*$", "| $id | $id | $mode | $thread | $thread | BOUND |"
    }
    W $mapPath $map

    $eventsPath = Join-Path $g 'RELAY_EVENTS.jsonl'
    $boot = [IO.File]::ReadAllText((Join-Path $root 'examples/RELAY_EVENTS.bootstrap.example.jsonl'), [Text.Encoding]::UTF8)
    $boot = $boot.Replace('example-project', 'streamline-demo').Replace('thread-core-example', 'tc').Replace('thread-planner-example', 'tp').Replace('thread-executor-example', 'te') -replace 'REPLACE_WITH_REAL_PLATFORM_[A-Z_]+', 'unit-fixture/ref'
    W $eventsPath ($boot.TrimEnd() + "`n")

    $summary = Join-Path $run 'summary.md'; W $summary "# Summary`nApproval Status: APPROVED`n"
    $platform = Join-Path $run 'platform.txt'; W $platform 'original platform records'

    Case 'startup readiness succeeds structurally without mandatory MCP evidence' {
        $r = Run 'check-startup-readiness.ps1' @('-RoleMapPath', $mapPath, '-EventsPath', $eventsPath, '-ExecutionId', 'example-bootstrap-execution', '-PlatformEvidencePath', $platform, '-ApprovedSummaryPath', $summary, '-AsJson')
        Assert ($r.Code -eq 0) $r.Text
        $json = $r.Text | ConvertFrom-Json
        Assert ($json.structure -eq 'VALID' -and $json.mcp_required -eq $false -and $json.external_advisor_mode -eq 'OPTIONAL_NOT_CONFIGURED' -and $json.may_start_mission -eq $false) $r.Text
        $r2 = Run 'check-startup-readiness.ps1' @('-RoleMapPath', $mapPath, '-EventsPath', $eventsPath, '-ExecutionId', 'example-bootstrap-execution', '-PlatformEvidencePath', $platform, '-ApprovedSummaryPath', $summary)
        Assert ($r2.Code -ne 0 -and $r2.Text -match 'MANUAL_REQUIRED') $r2.Text
        $zh = Join-Path $run 'summary-zh.md'; W $zh "# Summary`n用户审查与批准状态：APPROVED`n"
        $r3 = Run 'check-startup-readiness.ps1' @('-RoleMapPath', $mapPath, '-EventsPath', $eventsPath, '-ExecutionId', 'example-bootstrap-execution', '-PlatformEvidencePath', $platform, '-ApprovedSummaryPath', $zh, '-AsJson')
        Assert ($r3.Code -eq 0 -and ($r3.Text | ConvertFrom-Json).may_start_mission -eq $false) $r3.Text
    }

    W (Join-Path $g 't1.md') "PROJECT_ID: streamline-demo`nTASK_ID: T1`nSynthetic artifact.`n"
    W (Join-Path $g 't2.md') "PROJECT_ID: streamline-demo`nTASK_ID: T2`nSynthetic artifact.`n"
    $baseFormal = @(
        @{ event_id='e1'; schema_version=2; event='DISPATCH'; status='DISPATCH'; project_id='streamline-demo'; mission_id='M1'; task_id='T1'; execution_id='E1'; actor='mission-planner'; thread_id='tp'; target_thread_id='te'; target_handle='te'; evidence_ref='.ai-governance/t1.md'; contract_ref='.ai-governance/t1.md' },
        @{ event_id='e2'; schema_version=2; event='ACK'; status='ACK'; project_id='streamline-demo'; mission_id='M1'; task_id='T1'; execution_id='E1'; actor='build-executor'; thread_id='te'; evidence_ref='.ai-governance/t1.md' },
        @{ event_id='e3'; schema_version=2; event='WORKING'; status='WORKING'; project_id='streamline-demo'; mission_id='M1'; task_id='T1'; execution_id='E1'; actor='build-executor'; thread_id='te'; evidence_ref='.ai-governance/t1.md' },
        @{ event_id='e4'; schema_version=2; event='BLOCKED'; status='BLOCKED'; project_id='streamline-demo'; mission_id='M1'; task_id='T1'; execution_id='E1'; actor='build-executor'; thread_id='te'; evidence_ref='.ai-governance/t1.md' },
        @{ event_id='e5'; schema_version=2; event='ESCALATE'; status='ESCALATE'; project_id='streamline-demo'; mission_id='M1'; task_id='T1'; execution_id='E1'; actor='mission-planner'; thread_id='tp'; evidence_ref='.ai-governance/t1.md' }
    ) | ForEach-Object { $_ | ConvertTo-Json -Compress }

    $pivot = @{ event_id='e6'; schema_version=2; event='DISPATCH'; status='DISPATCH'; project_id='streamline-demo'; mission_id='M1'; task_id='T2'; execution_id='E2'; actor='mission-planner'; thread_id='tp'; target_thread_id='te'; target_handle='te'; evidence_ref='.ai-governance/t2.md'; contract_ref='.ai-governance/t2.md'; parked_ref='.ai-governance/PENDING-HUMAN-APPROVALS.md'; parked_task_id='T1' } | ConvertTo-Json -Compress
    $queuePath = Join-Path $g 'PENDING-HUMAN-APPROVALS.md'
    $queue = [IO.File]::ReadAllText($queuePath, [Text.Encoding]::UTF8)
    Case 'empty approval queue cannot establish parking' {
        W $eventsPath ((@($baseFormal)+@($pivot)) -join "`n")
        $r = Run 'check-relay.ps1' @('-ProjectPath', $project)
        Assert ($r.Code -ne 0 -and $r.Text -match 'PARKED_TASK_NOT_REGISTERED') $r.Text
    }
    $row = '| A1 | T1 | Human decision | Hold | T1 | T2 | WAITING |'
    W $queuePath ($queue.Replace('| (暂无) | - | - | - | - | - | - |', $row))
    Case 'park-and-pivot allows dispatching an independent task after ESCALATE' {
        W $eventsPath (($boot.TrimEnd() + "`n" + ($baseFormal -join "`n") + "`n" + $pivot + "`n"))
        $r = Run 'check-relay.ps1' @('-ProjectPath', $project)
        Assert ($r.Code -eq 0 -and $r.Text -match 'structure valid') $r.Text
    }

    Case 'park-and-pivot rejects silently restarting the same parked task without resolution_ref' {
        $selfRestart = @{ event_id='e6b'; schema_version=2; event='DISPATCH'; status='DISPATCH'; project_id='streamline-demo'; mission_id='M1'; task_id='T1'; execution_id='E2'; actor='mission-planner'; thread_id='tp'; target_thread_id='te'; target_handle='te'; evidence_ref='.ai-governance/t1.md'; contract_ref='.ai-governance/t1.md'; parked_ref='.ai-governance/PENDING-HUMAN-APPROVALS.md'; parked_task_id='T1' } | ConvertTo-Json -Compress
        W $eventsPath (($boot.TrimEnd() + "`n" + ($baseFormal -join "`n") + "`n" + $selfRestart + "`n"))
        $r = Run 'check-relay.ps1' @('-ProjectPath', $project)
        Assert ($r.Code -ne 0 -and $r.Text -match 'PARKED_TASK_CANNOT_SELF_DISPATCH') $r.Text
    }

    Case 'ESCALATE to DISPATCH without resolution_ref or parked_ref remains rejected' {
        $missingBoth = @{ event_id='e6c'; schema_version=2; event='DISPATCH'; status='DISPATCH'; project_id='streamline-demo'; mission_id='M1'; task_id='T2'; execution_id='E2'; actor='mission-planner'; thread_id='tp'; target_thread_id='te'; target_handle='te'; evidence_ref='.ai-governance/t2.md'; contract_ref='.ai-governance/t2.md' } | ConvertTo-Json -Compress
        W $eventsPath (($boot.TrimEnd() + "`n" + ($baseFormal -join "`n") + "`n" + $missingBoth + "`n"))
        $r = Run 'check-relay.ps1' @('-ProjectPath', $project)
        Assert ($r.Code -ne 0 -and $r.Text -match 'missing or empty resolution_ref') $r.Text
    }
    Case 'parked task persists through a complete independent relay and actual append writer' {
        $history = @($baseFormal)+@($pivot)
        foreach ($state in @('ACK','WORKING','HANDOFF','REVIEW','PASS')) {
            $ev = $pivot | ConvertFrom-Json | Select-Object -ExcludeProperty parked_ref,parked_task_id
            $ev.event_id='t2-'+$state; $ev.event=$state; $ev.status=$state
            if ($state -in @('ACK','WORKING','HANDOFF')) { $ev.actor='build-executor'; $ev.thread_id='te' }
            if ($state -eq 'HANDOFF') { $ev.target_thread_id='tp'; $ev.target_handle='tp'; $ev | Add-Member handoff_ref '.ai-governance/t2.md' }
            if ($state -in @('REVIEW','PASS')) { $ev | Add-Member review_ref '.ai-governance/t2.md' }
            $history += ($ev | ConvertTo-Json -Compress)
        }
        W $eventsPath (($history -join "`n")+"`n")
        $r=Run 'check-relay.ps1' @('-ProjectPath',$project)
        Assert ($r.Code -eq 0 -and $r.Text -match 'pending_parked_tasks=1' -and $r.Text -match 'structural_completion=false') $r.Text
        $resume = $baseFormal[0] | ConvertFrom-Json
        $resume.event_id='resume'; $resume.execution_id='E3'
        $eventPath=Join-Path $run 'resume.json'; W $eventPath ($resume | ConvertTo-Json -Compress)
        $hash=(Get-FileHash $eventsPath).Hash
        $r=Run 'add-relay-event.ps1' @('-ProjectPath',$project,'-EventPath',$eventPath,'-ExpectedLogHash',$hash)
        Assert ($r.Code -ne 0 -and $r.Text -match 'PARKED_TASK_REQUIRES_RESOLUTION' -and (Get-FileHash $eventsPath).Hash -eq $hash) $r.Text
        $complete=@{event='MISSION_COMPLETE';role_id='MISSION_PLANNER';thread_id='tp';project_id='streamline-demo';execution_id='complete';mission_id='M1';evidence='fixture';evidence_ref='.ai-governance/t2.md'} | ConvertTo-Json -Compress
        W $eventsPath ((($history+@($complete)) -join "`n")+"`n")
        $r=Run 'check-relay.ps1' @('-ProjectPath',$project)
        Assert ($r.Code -ne 0 -and $r.Text -match 'MISSION_HAS_PENDING_PARKED_TASKS') $r.Text
        $other=$pivot | ConvertFrom-Json; $other.mission_id='M2'
        W $eventsPath ((@($baseFormal)+@(($other|ConvertTo-Json -Compress))) -join "`n")
        $r=Run 'check-relay.ps1' @('-ProjectPath',$project)
        Assert ($r.Code -ne 0 -and $r.Text -match 'PARKED_MISSION_MISMATCH') $r.Text
        W $eventsPath (($history -join "`n")+"`n")
        $resume | Add-Member resolution_ref '.ai-governance/t1-decision.md'
        W (Join-Path $g 't1-decision.md') "PROJECT_ID: streamline-demo`nTASK_ID: T1`nDECISION: APPROVED`nHUMAN_DECISION_REF: synthetic-test-only`n"
        W $eventPath ($resume | ConvertTo-Json -Compress)
        $r=Run 'add-relay-event.ps1' @('-ProjectPath',$project,'-EventPath',$eventPath,'-ExpectedLogHash',(Get-FileHash $eventsPath).Hash)
        Assert ($r.Code -eq 0 -and $r.Text -match 'RELAY_EVENT_APPENDED') $r.Text
        W (Join-Path $g 't1-cancel.md') "PROJECT_ID: streamline-demo`nTASK_ID: T1`nDECISION: CANCELLED`nHUMAN_DECISION_REF: synthetic-test-only`n"
        $cancel=@{event_id='cancel';schema_version=2;event='PARKED_TASK_CANCELLED';role_id='MISSION_PLANNER';thread_id='tp';project_id='streamline-demo';execution_id='cancel';mission_id='M1';task_id='T1';evidence='fixture';evidence_ref='.ai-governance/t1-cancel.md';resolution_ref='.ai-governance/t1-cancel.md'} | ConvertTo-Json -Compress
        W $eventsPath (($history -join "`n")+"`n")
        W $eventPath $cancel
        $r=Run 'add-relay-event.ps1' @('-ProjectPath',$project,'-EventPath',$eventPath,'-ExpectedLogHash',(Get-FileHash $eventsPath).Hash)
        Assert ($r.Code -eq 0 -and $r.Text -match 'RELAY_EVENT_APPENDED') $r.Text
        W $eventsPath ((($history+@($cancel,$complete)) -join "`n")+"`n")
        $r=Run 'check-relay.ps1' @('-ProjectPath',$project)
        Assert ($r.Code -eq 0 -and $r.Text -match 'pending_parked_tasks=0' -and $r.Text -match 'structural_completion=true') $r.Text
    }
} finally {
    if (Test-Path -LiteralPath $run) { Remove-Item -LiteralPath $run -Recurse -Force }
}

Write-Output "V0.1.7 streamline regressions: $passed passed, $($failed.Count) failed"
if ($failed.Count) { throw ($failed -join "`n") }
