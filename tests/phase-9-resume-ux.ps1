$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$run = Join-Path $root ('.test-artifacts/resume-ux-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run | Out-Null
$shell = (Get-Process -Id $PID).Path
$failed = New-Object 'System.Collections.Generic.List[string]'
$passed = 0
function Write-Utf8($Path, $Text) { [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false)) }
function Run($Name, [hashtable]$Arguments) {
    $argsList = @()
    foreach ($key in $Arguments.Keys) { $argsList += "-$key"; $argsList += [string]$Arguments[$key] }
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $output = & $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root "scripts/$Name") @argsList 2>&1 | Out-String
        return [pscustomobject]@{ Code=$LASTEXITCODE; Text=$output }
    } finally { $ErrorActionPreference = $old }
}
function Assert($Condition, $Message) { if (-not $Condition) { throw $Message } }
function Case($Name, [scriptblock]$Body) {
    try { & $Body; $script:passed++; Write-Output "PASS $Name" }
    catch { $script:failed.Add("$Name : $($_.Exception.Message)"); Write-Output "FAIL $Name" }
}
function New-Project($Name) {
    $path = Join-Path $run $Name
    New-Item -ItemType Directory -Path $path | Out-Null
    $r = Run 'init-governance.ps1' @{ProjectPath=$path;ProjectId='resume-fixture'}
    Assert ($r.Code -eq 0) $r.Text
    return $path
}
try {
    # All messages below are synthetic local fixtures, not platform evidence.
    Case 'prompt interview needs no project, native team or workspace scan' {
        $cli=Join-Path $root 'scripts/get-onboarding-status.ps1'
        $ask=& $cli -PromptOnly -PlanningGaps @('Quality','Budget') -AsJson | ConvertFrom-Json
        Assert ($ask.stage -eq 'PROMPT_ONLY' -and !$ask.may_start_mission -and !$ask.planning.authority_granted) 'Prompt mode entered the project flow'
        Assert ($ask.planning.action -eq 'ASK_ONE' -and $ask.planning.focus -eq 'Quality' -and $ask.planning.question -is [string]) 'Interview lost the highest impact gap'
        Assert (!$ask.planning.requires_native_verification -and !$ask.installation -and !$ask.memory) 'Prompt mode loaded project context'
        $ready=& $cli -PromptOnly -PlanningGaps @() -AsJson | ConvertFrom-Json
        Assert ($ready.planning.action -eq 'CONFIRM_PROMPT' -and $ready.planning.question) 'Missing one prompt confirmation'
        $direct=& $cli -PromptOnly -PlanningIntent Draft -PlanningGaps @('Materials') -AsJson | ConvertFrom-Json
        Assert ($direct.planning.action -eq 'PROMPT_ONLY' -and !$direct.planning.question -and $direct.planning.open_items[0] -eq 'Materials') 'Direct output invented answers or asked again'
        $approved=& $cli -PlanningIntent PromptOnly -AsJson | ConvertFrom-Json
        Assert ($approved.planning.action -eq 'PROMPT_ONLY' -and !$approved.may_start_mission -and !$approved.planning.question) 'Confirmed prompt was re-interviewed'
    }
    Case 'prompt controls respect a skipped prerequisite, a proposal and a local revision' {
        $cli=Join-Path $root 'scripts/get-onboarding-status.ps1'
        $skip=& $cli -PromptOnly -PlanningIntent Skip -PlanningGaps @('Materials','Evidence') -AsJson | ConvertFrom-Json
        Assert ($skip.planning.deferred -eq 'Materials' -and $skip.planning.focus -eq 'Evidence') 'Skipped input was asked again'
        $choice=& $cli -PromptOnly -PlanningIntent Decide -PlanningGaps @('Budget') -AsJson | ConvertFrom-Json
        Assert ($choice.planning.proposal_only -eq 'Budget' -and !$choice.planning.authority_granted) 'Delegated choice granted spending authority'
        $edit=& $cli -PromptOnly -PlanningIntent Revise -PlanningGaps @('Quality') -AsJson | ConvertFrom-Json
        Assert ($edit.planning.focus -eq 'Quality' -and $edit.planning.open_items.Count -eq 1) 'Revision restarted the interview'
    }
    $project = New-Project 'complete'
    $g = Join-Path $project '.ai-governance'
    $mapPath = Join-Path $g 'ROLE-MAP.md'
    $map = [IO.File]::ReadAllText($mapPath)
    foreach ($role in @('CORE_ARCHITECT','MISSION_PLANNER','BUILD_EXECUTOR')) {
        $thread = @{CORE_ARCHITECT='thread-core-example';MISSION_PLANNER='thread-planner-example';BUILD_EXECUTOR='thread-executor-example'}[$role]
        $mode = if ($role -eq 'CORE_ARCHITECT') { 'CURRENT_CONTEXT | REUSE_CURRENT' } else { 'CREATED_THREAD | ENSURE' }
        $map = $map -replace "(?m)^\| $role \|.*$", "| $role | $role | $mode | $thread | $thread | BOUND |"
    }
    Write-Utf8 $mapPath $map
    Case 'no interview before local handshake checks' {
        $s=& (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -PlanningGaps @('Scope') -DiscoveryRoots $run -AsJson | ConvertFrom-Json
        Assert ($s.stage -eq 'VERIFY_COMMUNICATION' -and $s.planning.action -eq 'KEEP_STAGE' -and !$s.planning.question) 'Interview preceded contact checks'
    }
    $eventsPath = Join-Path $g 'RELAY_EVENTS.jsonl'
    $events = [IO.File]::ReadAllText((Join-Path $root 'examples/RELAY_EVENTS.bootstrap.example.jsonl'))
    $events = $events.Replace('example-project','resume-fixture') -replace 'REPLACE_WITH_REAL_PLATFORM_[A-Z_]+','unit-fixture/reference'
    Write-Utf8 $eventsPath $events
    # Gaps are selected by the host, not inferred from the fixture's text.
    function Advice($intent,$gaps,$role='CORE_ARCHITECT') {
        $opts=@{ProjectPath=$project;DiscoveryRoots=@($run);Role=$role;PlanningIntent=$intent;PlanningGaps=$gaps;AsJson=$true}
        $response=& (Join-Path $root 'scripts/get-onboarding-status.ps1') @opts | ConvertFrom-Json
        Assert (!$response.may_start_mission -and !$response.planning.authority_granted) 'Planning granted authority'
        return $response
    }
    Case 'ambiguous goal selects one high-impact gap without recording a fact or event' {
        $before=(Get-FileHash $eventsPath).Hash
        $s=Advice 'Discuss' @('Scope','Audience','Acceptance')
        Assert ($s.stage -eq 'HUMAN_REVIEW_REQUIRED' -and $s.planning.requires_native_verification) 'File-based handshake granted clearance'
        Assert ($s.planning.action -eq 'ASK_ONE' -and $s.planning.focus -eq 'Scope' -and $s.planning.question -is [string]) 'Missing first question'
        Assert (([regex]::Matches($s.planning.question,'[?\uFF1F]')).Count -eq 1) 'Bundled questions'
        Assert ((Get-FileHash $eventsPath).Hash -eq $before -and (Get-Item (Join-Path $g 'PROJECT-MEMORY.jsonl')).Length -eq 0) 'Interview wrote history'
        Assert ((Advice 'Discuss' @('Scope') 'MISSION_PLANNER').planning.action -eq 'KEEP_STAGE') 'Planner started a second interview'
    }
    Case 'clear request goes straight to a draft and prompt-only requests stop before approval' {
        $clear=Advice 'Discuss' @()
        Assert ($clear.planning.action -eq 'DRAFT_SUMMARY' -and !$clear.planning.question) 'Complete requirements caused another interview'
        $direct=Advice 'Draft' @('Risk','Audience')
        Assert ($direct.planning.action -eq 'DRAFT_SUMMARY' -and !$direct.planning.question -and $direct.planning.open_items.Count -eq 2) 'Direct generation lost unresolved items'
        Assert ((Advice 'PromptOnly' @('Goal')).planning.action -eq 'PROMPT_ONLY') 'Prompt request became a summary'
        Assert (!(Test-Path (Join-Path $g 'PROJECT-STARTUP-SUMMARY.md'))) 'Draft was persisted as an approved baseline'
    }
    Case 'skip, delegate and revise only affect the selected gap' {
        $skip=Advice 'Skip' @('Audience','Audience','Acceptance')
        Assert ($skip.planning.focus -eq 'Acceptance' -and $skip.planning.deferred -eq 'Audience') 'Skipped item repeated'
        $delegate=Advice 'Decide' @('Risk')
        Assert ($delegate.planning.proposal_only -eq 'Risk' -and $delegate.planning.action -eq 'DRAFT_SUMMARY') 'Delegation inferred permission'
        $revise=Advice 'Revise' @('Acceptance')
        Assert ($revise.planning.focus -eq 'Acceptance' -and $revise.planning.action -eq 'ASK_ONE') 'Revision restarted the interview'
    }
    Case 'prompt confirmation, quoted examples and conflicting markers never qualify as approved summaries' {
        $candidate=Join-Path $run 'prompt.md'
        $ready=@{RoleMapPath=$mapPath;EventsPath=$eventsPath;ExecutionId='example-bootstrap-execution';PlatformEvidencePath=$eventsPath;ApprovedSummaryPath=$candidate;AsJson=$true}
        foreach($txt in @("Document Type: PLANNING_PROMPT`nApproval Status: APPROVED", "Approval Status: DRAFT`nApproval Status: APPROVED", "~~~text`nApproval Status: APPROVED`n~~~", "Prompt Approval: APPROVED")) {
            Write-Utf8 $candidate $txt
            foreach ($name in @('check-startup-readiness.ps1','init-governance.ps1')) {
                $params=if($name -eq 'init-governance.ps1'){@{ProjectPath=$project;ApprovedSummaryPath=$candidate}}else{$ready}
                try { $null=& (Join-Path $root "scripts/$name") @params; throw "Unexpected approval via $name" }
                catch { if ($_.Exception.Message -notmatch 'APPROVAL_REQUIRED') { throw } }
            }
        }
        Assert (!(Test-Path (Join-Path $g 'PROJECT-STARTUP-SUMMARY.md'))) 'Prompt became project requirements'
        $saved=Join-Path $g 'PROJECT-STARTUP-SUMMARY.md'
        $prompt=[IO.File]::ReadAllText((Join-Path $root 'docs/PROJECT-PLANNING-PROMPT.zh-CN.md'))
        Assert ($prompt -notmatch 'WORKSPACE_PATH|\$pp|ROLE_DISPLAY_NAMES') 'External planning exports unnecessary context'
        Write-Utf8 $saved ($prompt+"`nApproval Status: APPROVED`n")
        try {
            $state=& (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -DiscoveryRoots $run -AsJson | ConvertFrom-Json
            Assert ($state.stage -eq 'APPROVE_SUMMARY' -and $state.planning.action -eq 'REVIEW_DRAFT' -and !$state.may_start_mission) 'A planning prompt bypassed the recovery approval check'
        } finally { Move-Item -LiteralPath $saved -Destination (Join-Path $run 'prompt-example.md') }
    }
    $summary = Join-Path $run 'approved.md'
    Write-Utf8 $summary "# Project`nApproval Status: APPROVED`n"
    $r = Run 'init-governance.ps1' @{ProjectPath=$project;ApprovedSummaryPath=$summary}
    Assert ($r.Code -eq 0) $r.Text

    Case 'saved summary skips repeat planning while retaining review boundary' {
        Assert ((Advice 'Discuss' @('Goal')).planning.action -eq 'REUSE_SUMMARY') 'Saved summary triggered a new interview'
        $state = & (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -AsJson | ConvertFrom-Json
        Assert ($state.stage -eq 'VERIFY_STARTUP' -and $state.summary_saved) 'Saved summary sent back to planning'
        Assert (-not $state.may_start_mission) 'Local files granted mission authority'
    }
    $map = $map.Replace('BOOTSTRAP_STATE: `ACTIVE`','BOOTSTRAP_STATE: `COMPLETE`')
    Write-Utf8 $mapPath $map
    Write-Utf8 (Join-Path $g 'task-fixture.md') "PROJECT_ID: resume-fixture`nTASK_ID: T-1`nOutcome ID: EXPORT`nRequired Delivery Level: ISOLATED_TESTED`nAcceptance Criteria: Total is 60`nStop Condition: One local run`nSynthetic task artifact, not platform evidence.`n"
    $formal = foreach ($state in @('DISPATCH','ACK','WORKING','HANDOFF')) {
        $e=[ordered]@{schema_version=2;event=$state;status=$state;project_id='resume-fixture';mission_id='M-1';task_id='T-1';execution_id='E-1';actor=$(if($state -eq 'DISPATCH'){'mission-planner'}else{'build-executor'});thread_id=$(if($state -eq 'DISPATCH'){'thread-planner-example'}else{'thread-executor-example'});evidence_ref='.ai-governance/task-fixture.md'}
        if($state -eq 'DISPATCH'){$e.contract_ref='.ai-governance/task-fixture.md';$e.outcome_id='EXPORT';$e.required_delivery_level='ISOLATED_TESTED';$e.target_thread_id='thread-executor-example';$e.target_handle='thread-executor-example'}
        if($state -eq 'HANDOFF'){$e.handoff_ref='.ai-governance/task-fixture.md';$e.target_thread_id='thread-planner-example';$e.target_handle='thread-planner-example'}
        $e | ConvertTo-Json -Compress
    }
    Write-Utf8 $eventsPath ($events.TrimEnd() + "`n" + ($formal -join "`n") + "`n")
    Case 'completed startup shows current handoff without restarting bootstrap' {
        $mission=Join-Path $g 'CURRENT_MISSION.md'
        $originalMission=[IO.File]::ReadAllText($mission)
        Write-Utf8 $mission "- Mission ID: M-1`n- User Outcome: Export opens in the target app`n- Stop Condition: One local run`n- Open Assumptions: Sample only`n## Previous`n- User Outcome: stale`n"
        $resume=Advice 'Discuss' @('Goal','Audience')
        Assert ($resume.planning.action -eq 'REUSE_SUMMARY' -and !$resume.planning.question -and $resume.current_task -eq 'T-1') 'Resumed work started an interview'
        $change=Advice 'Revise' @('Scope')
        Assert ($change.planning.action -eq 'REVIEW_CHANGE' -and $change.relay_status -eq 'HANDOFF') 'Scope change overwrote active work'
        Assert ($change.planning.focus -eq 'Scope' -and $change.planning.question -and !$change.planning.authority_granted) 'Change lost its only affected question'
        $known=Advice 'Revise' @()
        Assert ($known.planning.action -eq 'REVIEW_CHANGE' -and !$known.planning.question) 'Clear edit opened a new interview'
        Assert ($resume.memory.mission.user_outcome -eq 'Export opens in the target app' -and $resume.memory.mission.stop_condition -eq 'One local run' -and $resume.memory.mission.open_assumptions -eq 'Sample only') 'Lost PP context during recovery'
        Assert ($resume.memory.outcome_id -eq 'EXPORT' -and $resume.memory.required_delivery_level -eq 'ISOLATED_TESTED') 'Lost dispatch evidence requirement at handoff'
        Write-Utf8 $mission $originalMission
        $before = (Get-FileHash -LiteralPath $eventsPath).Hash
        $state = & (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -AsJson | ConvertFrom-Json
        Assert ($state.stage -eq 'RESUME_RELAY') 'Completed startup was reset'
        Assert ($state.current_task -eq 'T-1' -and $state.relay_status -eq 'HANDOFF') 'Current task handoff was hidden'
        Assert (-not $state.may_start_mission) 'COMPLETE was treated as authenticated authorization'
        Assert ((Get-FileHash -LiteralPath $eventsPath).Hash -eq $before) 'Read-only status modified history'
    }
    Case 'repeat initialization reports recorded complete state accurately' {
        $r = Run 'init-governance.ps1' @{ProjectPath=$project}
        Assert ($r.Code -eq 0 -and $r.Text -match 'BOOTSTRAP_STATE=COMPLETE' -and $r.Text -notmatch 'BOOTSTRAP_STATE=ACTIVE') 'Resume falsely reports active initialization'
    }
    Case 'orphaned event history cannot acquire a new project registry' {
        $orphan = Join-Path $run 'orphan'; $og = Join-Path $orphan '.ai-governance'
        New-Item -ItemType Directory -Path $og -Force | Out-Null
        Write-Utf8 (Join-Path $og 'RELAY_EVENTS.jsonl') $events
        $r = Run 'init-governance.ps1' @{ProjectPath=$orphan}
        Assert ($r.Code -ne 0 -and $r.Text -match 'ROLE_MAP_RECOVERY_REQUIRED') 'Existing history received a fresh identity'
        Assert (@(Get-ChildItem -LiteralPath $og -Recurse -File).Count -eq 1) 'Failed recovery wrote new records'
    }
    Case 'missing historical log cannot be replaced with an empty log' {
        $missing = Join-Path $run 'missing-log'; $mg = Join-Path $missing '.ai-governance'
        New-Item -ItemType Directory -Path $mg -Force | Out-Null
        Write-Utf8 (Join-Path $mg 'ROLE-MAP.md') ($map.Replace($project,$missing))
        $r = Run 'init-governance.ps1' @{ProjectPath=$missing}
        Assert ($r.Code -ne 0 -and $r.Text -match 'RELAY_HISTORY_RECOVERY_REQUIRED') 'Missing history was silently reinitialized'
        Assert (-not (Test-Path -LiteralPath (Join-Path $mg 'RELAY_EVENTS.jsonl'))) 'Empty replacement history created'
    }
    Case 'general validator detects a lost registry in an otherwise intact project' {
        $broken = New-Project 'lost-registry'
        Move-Item -LiteralPath (Join-Path $broken '.ai-governance/ROLE-MAP.md') -Destination (Join-Path $run 'saved-role-map.md')
        $r = Run 'validate-governance.ps1' @{ProjectPath=$broken}
        Assert ($r.Code -ne 0 -and $r.Text -match 'ROLE-MAP') 'General validation passed without any role registry'
    }
    Case 'complete marker cannot conceal a missing approved summary' {
        $savedSummary = Join-Path $g 'PROJECT-STARTUP-SUMMARY.md'
        $backup = Join-Path $run 'saved-summary.md'
        Move-Item -LiteralPath $savedSummary -Destination $backup
        try {
            $state = & (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -AsJson | ConvertFrom-Json
            Assert ($state.stage -eq 'REPAIR_RECORDS' -and $state.structure -eq 'INVALID' -and -not $state.may_start_mission) 'Incomplete records reported as resumable'
            Assert ($state.diagnostic -eq 'COMPLETED_STARTUP_SUMMARY_MISSING_OR_UNAPPROVED') 'Missing summary diagnostic was lost'
        } finally { Move-Item -LiteralPath $backup -Destination $savedSummary }
    }
    Case 'business recovery ACK does not replace the team handshake' {
        $original=[IO.File]::ReadAllText($eventsPath)
        $taskAck=@{event='RECOVERY_ACK';project_id='resume-fixture';execution_id='E-1';task_id='T-1';role_id='BUILD_EXECUTOR';thread_id='thread-executor-example';evidence='synthetic/task-recovery-only'}
        Write-Utf8 $eventsPath ($original+($taskAck|ConvertTo-Json -Compress)+"`n")
        try {
            $before=(Get-FileHash $eventsPath).Hash
            $state=& (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -AsJson | ConvertFrom-Json
            Assert ($state.stage -eq 'RESUME_RELAY' -and $state.current_task -eq 'T-1') ($state|ConvertTo-Json -Depth 5)
            Assert (-not $state.may_start_mission -and (Get-FileHash $eventsPath).Hash -eq $before) 'Recovery granted authority or changed history'
        } finally { Write-Utf8 $eventsPath $original }
    }
    Case 'conflicting current snapshot prevents resuming a stale logged task' {
        $snapshot=Join-Path $g 'CURRENT_TASK.md'
        Write-Utf8 $snapshot "# Current task`nTASK_ID: T-2`n"
        try {
            $before=(Get-FileHash $eventsPath).Hash
            $state=& (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -AsJson | ConvertFrom-Json
            Assert ($state.stage -eq 'RECONCILE_CURRENT_TASK' -and $state.task_consistency -eq 'MISMATCH') ($state|ConvertTo-Json -Depth 5)
            Assert ((Advice 'Draft' @()).planning.action -eq 'KEEP_STAGE') 'A draft overrode a recovery conflict'
            Assert ($null -eq $state.current_task -and $state.last_logged_task -eq 'T-1') 'Stale task was presented as current'
            Assert ($state.task_snapshots[0].task_ids[0] -eq 'T-2' -and -not $state.may_start_mission) 'Conflicting evidence was hidden or authenticated'
            Assert ((Get-FileHash $eventsPath).Hash -eq $before) 'Status check repaired history'
            Write-Utf8 $snapshot "# Current task`nTASK_ID: T-1`n## Historical context`nOld TASK-999 was retired.`n"
            $state=& (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -AsJson | ConvertFrom-Json
            Assert ($state.stage -eq 'RESUME_RELAY' -and $state.task_consistency -eq 'MATCH_UNVERIFIED') 'Historical mention created a false conflict'
        } finally { Remove-Item -LiteralPath $snapshot }
    }
    Case 'legacy task heading and invalid history remain visible together' {
        $snapshot=Join-Path $g 'CURRENT_TASK.md'
        $original=[IO.File]::ReadAllText($eventsPath)
        Write-Utf8 $snapshot "# Current Task`n`nFixture date. DEMO-M008-T130 / execution-current. Reported delivery only.`n`nOld DEMO-M008-T042 is historical.`n"
        Write-Utf8 $eventsPath ($original+'{"event":"WORKING","status":"WORKING","project_id":"resume-fixture","task_id":"T-1"}'+"`n")
        try {
            $before=(Get-FileHash $eventsPath).Hash
            $state=& (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -AsJson | ConvertFrom-Json
            Assert ($state.stage -eq 'RECONCILE_CURRENT_TASK' -and $state.structure -eq 'INVALID' -and $state.diagnostic) ($state|ConvertTo-Json -Depth 5)
            Assert ($state.task_snapshots[0].task_ids[0] -eq 'DEMO-M008-T130' -and $null -eq $state.current_task) 'Legacy current task was hidden or guessed'
            Assert ((Get-FileHash $eventsPath).Hash -eq $before -and -not $state.may_start_mission) 'History or authority changed'
        } finally { Write-Utf8 $eventsPath $original; Remove-Item -LiteralPath $snapshot }
    }
    Case 'onboarding exposes duplicate installations and source version read-only' {
        $discovery=Join-Path $run 'isolated-skills'
        foreach($name in @('current','old-test')){
            $folder=Join-Path $discovery $name
            New-Item -ItemType Directory -Path $folder -Force | Out-Null
            Write-Utf8 (Join-Path $folder 'SKILL.md') "---`nname: ai-dev-governance`ndescription: Fixture`n---`n"
        }
        Write-Utf8 (Join-Path $discovery 'current/runtime-files.json') '{"package_version":"0.1.3"}'
        $state=& (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -DiscoveryRoots $discovery -AsJson | ConvertFrom-Json
        Assert ($state.stage -eq 'RESUME_RELAY' -and $state.installation.conflict -and $state.installation.read_only) ($state|ConvertTo-Json -Depth 5)
        Assert ($state.installation.source_package_version -eq (Get-Content (Join-Path $root 'runtime-files.json') -Raw|ConvertFrom-Json).package_version) 'Source version not exposed'
        Assert ($state.policy.checked_package_version -eq $state.installation.source_package_version -and $state.policy.checked_package_path -eq $root -and $state.policy.installed_package_version -eq $state.policy.checked_package_version) 'Policy source or legacy alias is inconsistent'
        Assert (@($state.installation.installations|Where-Object package_version -eq 'UNKNOWN').Count -eq 1) 'Unknown old version hidden'
        Assert (@(Get-ChildItem $discovery -Directory).Count -eq 2 -and -not $state.may_start_mission) 'Inspection installed or activated a Skill'
    }
    Case 'latest incomplete recovery blocks stale completed handshake reuse' {
        $hello = ($events -split "`n" | Where-Object { $_ -match '"event":"BOOTSTRAP_HELLO"' } | Select-Object -First 1) | ConvertFrom-Json
        $hello.event='RECOVERY_HELLO'; $hello.execution_id='recovery-new'
        [IO.File]::AppendAllText($eventsPath, (($hello | ConvertTo-Json -Compress) + "`n"), [Text.UTF8Encoding]::new($false))
        $state = & (Join-Path $root 'scripts/get-onboarding-status.ps1') -ProjectPath $project -AsJson | ConvertFrom-Json
        Assert ($state.stage -eq 'VERIFY_COMMUNICATION' -and $state.structure -ne 'VALID' -and $state.diagnostic) 'Incomplete recovery was hidden by old success'
        Assert ((Advice 'Discuss' @('Scope')).planning.action -eq 'KEEP_STAGE') 'Planning hid an incomplete recovery'
    }
} finally {
    $parent = [IO.Path]::GetFullPath((Join-Path $root '.test-artifacts')) + [IO.Path]::DirectorySeparatorChar
    if ([IO.Path]::GetFullPath($run).StartsWith($parent, [StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $run -Recurse -Force }
}
Write-Output "Resume UX regressions: $passed passed, $($failed.Count) failed (local fixtures only)"
if ($failed.Count) { throw ($failed -join "`n") }
