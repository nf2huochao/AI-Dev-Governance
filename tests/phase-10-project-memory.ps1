# Local synthetic artifacts exercise the real init, append, resume and validation scripts.
# No platform messages, user approval or business outcome are attested by this test.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$scripts = Join-Path $root 'scripts'
$run = Join-Path $root ('.test-artifacts/memory-' + [guid]::NewGuid().ToString('N'))
$project = Join-Path $run 'fixture'
$g = Join-Path $project '.ai-governance'
$log = Join-Path $g 'RELAY_EVENTS.jsonl'
$index = Join-Path $g 'PROJECT-MEMORY.jsonl'
$map = Join-Path $g 'ROLE-MAP.md'
$inputFile = Join-Path $run 'input.json'
$passed = 0
function Save($path,$value) { [IO.File]::WriteAllText($path,$value,[Text.UTF8Encoding]::new($false)) }
function Assert($ok,$why) { if (-not $ok) { throw $why } }
function Reject([scriptblock]$action,$expected) {
    try { & $action } catch { if ($_.Exception.Message -match $expected) { return }; throw }
    throw "Expected rejection: $expected"
}
function Passed($name) { $script:passed++; Write-Output "PASS $name" }
function Status($role='CORE_ARCHITECT',$limit=8,$trace='') {
    & "$scripts/get-onboarding-status.ps1" -ProjectPath $project -AsJson -Role $role -ContextLimit $limit -MemoryId $trace -DiscoveryRoots $run | ConvertFrom-Json
}
function Record([hashtable]$fields) {
    if (!$fields.project_id) { $fields.project_id='local-example' }
    Save $inputFile (ConvertTo-Json -InputObject $fields -Compress)
    $null = & "$scripts/add-project-memory.ps1" -ProjectPath $project -EntryPath $inputFile
}
function Contract($task,$basis) {
    Save "$project/$task.md" "PROJECT_ID: local-example`nTASK_ID: $task`nMEMORY_REFS: $basis`n"
}
function Relay($task,$state,$refs=@(),$recheck='',[switch]$Preview) {
    $planner = $state -in @('DISPATCH','REVIEW','PASS','MISSION_COMPLETE')
    $evt = [ordered]@{schema_version=2; event_id="$task-$state"; event=$state; status=$state
        project_id='local-example'; mission_id='M1'; task_id=$task; execution_id="work-$task"
        evidence_ref="$task.md"; actor=$(if ($planner){'mission-planner'}else{'build-executor'})
        thread_id=$(if ($planner){'thread-planner-example'}else{'thread-executor-example'})}
    if ($state -eq 'DISPATCH') {
        $evt.contract_ref="$task.md"; $evt.target_handle=$evt.target_thread_id='thread-executor-example'
        if ($refs.Count) { $evt.memory_refs=@($refs) }
        if ($recheck) { $evt.rechecks_task_id=$recheck }
    }
    if ($state -eq 'HANDOFF') { $evt.handoff_ref="$task.md"; $evt.target_handle=$evt.target_thread_id='thread-planner-example' }
    if ($state -in @('REVIEW','PASS')) { $evt.review_ref="$task.md" }
    if ($state -eq 'MISSION_COMPLETE') { $evt.role_id='MISSION_PLANNER'; $evt.evidence='fixture' }
    Save $inputFile ($evt | ConvertTo-Json -Compress)
    $null = & "$scripts/add-relay-event.ps1" -ProjectPath $project -EventPath $inputFile -ExpectedLogHash (Get-FileHash $log).Hash -CheckOnly:$Preview
}
function Finish($task) { foreach ($state in @('ACK','WORKING','HANDOFF','REVIEW','PASS')) { Relay $task $state } }
try {
    $null = New-Item -ItemType Directory -Path $project -Force
    $null = & "$scripts/init-governance.ps1" -ProjectPath $project -ProjectId 'local-example'
    Assert ((Test-Path $index) -and (Get-Item $index).Length -eq 0 -and (Get-Item $log).Length -eq 0) 'New project must start with empty, separate logs'
    $text = [IO.File]::ReadAllText($map)
    foreach ($role in @('CORE_ARCHITECT','MISSION_PLANNER','BUILD_EXECUTOR')) {
        $thread = @{CORE_ARCHITECT='thread-core-example';MISSION_PLANNER='thread-planner-example';BUILD_EXECUTOR='thread-executor-example'}[$role]
        $mode = if ($role -eq 'CORE_ARCHITECT') { 'CURRENT_CONTEXT | REUSE_CURRENT' } else { 'CREATED_THREAD | ENSURE' }
        $text = $text -replace "(?m)^\| $role \|.*$", "| $role | $role | $mode | $thread | $thread | BOUND |"
    }
    Save $map $text
    $bootstrap = [IO.File]::ReadAllText((Join-Path $root 'examples/RELAY_EVENTS.bootstrap.example.jsonl'))
    Save $log ($bootstrap.Replace('example-project','local-example') -replace 'REPLACE_WITH_REAL_PLATFORM_[A-Z_]+','unit-fixture/reference')
    $approved = Join-Path $run 'approved.md'
    Save $approved "# Fixture`nApproval Status: APPROVED`n"
    $null = & "$scripts/init-governance.ps1" -ProjectPath $project -ApprovedSummaryPath $approved
    Save $map $text.Replace('BOOTSTRAP_STATE: `ACTIVE`','BOOTSTRAP_STATE: `COMPLETE`')
    Save (Join-Path $g 'CURRENT_MISSION.md') "- Mission ID: M1`n- Goal: ship draft`n- Out of Scope: publish`n- Completion Standard: source checked"
    foreach ($task in 'T1','T2','T3','T4') { Save "$project/$task.md" "PROJECT_ID: local-example`nTASK_ID: $task`n" }
    foreach ($file in 'decision','approval','price','review','currency','lesson','updated','other') { Save "$project/$file.md" "Fixture $file" }
    $v1 = @{id='D1';key='currency';kind='DECISION';state='CONFIRMED';summary='old terms';source_ref='decision.md';approval_ref='approval.md'}
    Record $v1
    Record @{id='F1';key='price';kind='FACT';state='VERIFIED';summary='based on old terms';source_ref='price.md';review_ref='review.md';depends_on=@('D1')}
    Record @{id='F2';key='margin';kind='FACT';state='VERIFIED';summary='computed margin';source_ref='currency.md';review_ref='review.md';depends_on=@('F1');mission_id='M1'}
    Record @{id='F3';key='other';kind='FACT';state='VERIFIED';summary='independent fact';source_ref='other.md';review_ref='review.md'}
    # F2 has two independent branches. The second branch may change much later.
    Record @{id='X1';key='fees';kind='FACT';state='VERIFIED';summary='fees';source_ref='lesson.md';review_ref='review.md'}
    Record @{id='BOTH';key='combined';kind='FACT';state='VERIFIED';summary='two inputs';source_ref='currency.md';review_ref='review.md';depends_on=@('F1','X1')}
    Contract 'T1' 'F2,BOTH'
    $hash = (Get-FileHash $log).Hash
    Reject { Relay 'T1' 'DISPATCH' -Preview } 'MEMORY_CONTRACT_MISMATCH'
    Relay 'T1' 'DISPATCH' @('F2','BOTH') -Preview
    Assert ((Get-FileHash $log).Hash -eq $hash) 'Preflight wrote a dispatch'
    Relay 'T1' 'DISPATCH' @('F2','BOTH')
    Finish 'T1'
    $before = [IO.File]::ReadAllText($index)
    $eventsBefore = (Get-FileHash $log).Hash
    $v2 = @{id='D2';key='currency';kind='DECISION';state='CONFIRMED';summary='new terms';source_ref='updated.md';approval_ref='approval.md';supersedes='D1';reason='new approved terms'}
    Record $v2
    $state = Status
    # The recovery reader must release snapshots so the next role can update them.
    $handle=[IO.File]::Open((Join-Path $g 'CURRENT_PHASE.md'),'Open','Read','None')
    $handle.Dispose()
    Assert ($state.stage -eq 'RECHECK_PROJECT_MEMORY' -and $state.memory.affected_tasks -contains 'T1') 'Closed task impact missing'
    Assert ($state.memory.invalidated.id -contains 'F2' -and $state.memory.current.id -contains 'D2' -and $state.memory.current.id -notcontains 'D1') 'Transitive invalidation failed'
    Assert ([IO.File]::ReadAllText($index).StartsWith($before) -and (Get-FileHash $log).Hash -eq $eventsBefore) 'Memory update rewrote history'
    Reject { Relay 'T2' 'DISPATCH' @('F3') -Preview } 'MEMORY_CONTRACT_MISMATCH'
    Contract 'T2' 'F2'
    Reject { Relay 'T2' 'DISPATCH' @('F2') } 'MEMORY_BASIS'
    Contract 'T2' 'F3'
    Relay 'T2' 'DISPATCH' @('F3')
    $state = Status 'BUILD_EXECUTOR'
    Assert ($state.stage -eq 'RESUME_RELAY' -and $state.memory.current.id -contains 'F3' -and $state.memory.current.id -notcontains 'D2') 'Independent work blocked or executor overexposed'
    Assert ($state.memory.mission.goal -eq 'ship draft' -and $state.memory.mission.out_of_scope -eq 'publish' -and !$state.may_start_mission) 'Missing recovery scope or unsafe authorization'
    Assert ($state.memory.affected_tasks -notcontains 'T1') 'Executor received unrelated task impact'
    Finish 'T2'
    Reject { Relay 'T2' 'MISSION_COMPLETE' } 'MEMORY_RECHECK_REQUIRED'
    Contract 'T3' 'F3'
    Reject { Relay 'T3' 'DISPATCH' @('F3') 'T1' } 'MEMORY_RECHECK_UNRELATED'
    Contract 'T3' 'D2'
    Save "$project/lesson.md" 'new fees'
    Reject { Relay 'T3' 'DISPATCH' @('D2') 'T1' -Preview } 'MEMORY_RECHECK_INCOMPLETE'
    Save "$project/lesson.md" 'Fixture lesson'
    Relay 'T3' 'DISPATCH' @('D2') 'T1'
    Finish 'T3'
    Assert ((Status).memory.affected_tasks.Count -eq 0) 'Reviewed replacement did not close impact'
    Passed 'A changed decision reopens only its dependent conclusions for review, never old relay events'
    Save "$project/lesson.md" 'later fees'
    $state=Status
    Assert ($state.memory.affected_inputs.T1 -contains 'X1' -and $state.memory.affected_inputs.T1 -notcontains 'D1') 'A prior correction masked a new failure'
    Reject { Relay 'T3' 'MISSION_COMPLETE' -Preview } 'MEMORY_RECHECK_REQUIRED'
    Save "$project/lesson.md" 'Fixture lesson'
    $trace=(Status 'CORE_ARCHITECT' 1 'D1').memory.trace
    Assert ($trace.status -eq 'SUPERSEDED:D2' -and $trace.linked_tasks -contains 'T1' -and !$trace.record.summary) 'Lost claim history or exposed old text'
    Assert ((Status 'BUILD_EXECUTOR' 1 'D1').memory.trace.status -eq 'NOT_IN_SCOPE_OR_UNKNOWN') 'Executor traced unrelated evidence'
    $savedIndex=[IO.File]::ReadAllText($index)
    Save $index ''
    Assert ((Status).diagnostic -match 'MEMORY_HISTORY_RECOVERY_REQUIRED') 'Empty history with live references passed'
    Save $index $savedIndex
    Save "$g/RELAY_STATE.md" "- Current Task: T3`n## History`n- Current Task: T1"
    Assert ((Status).stage -eq 'RESUME_RELAY') 'Historical snapshot disguised as active'
    Passed 'Multiple inputs, later changes, scope-limited trace and lost records'
    $bad = $v2.Clone(); $bad.id='D3'
    Reject { Record $bad } 'MEMORY_SUPERSESSION'
    $bad.supersedes='D2'; $bad.reason=''
    Reject { Record $bad } 'MEMORY_REASON'
    $bad.project_id='another'
    Reject { Record $bad } 'MEMORY_PROJECT'
    $bad = @{id='X';key='x';kind='FACT';state='VERIFIED';summary='claim';source_ref='price.md'}
    Reject { Record $bad } 'MEMORY_REVIEW'
    $bad.review_ref='price.md'
    Reject { Record $bad } 'MEMORY_DISTINCT'
    $bad.review_ref='review.md'; $bad.source_ref='../approved.md'
    Reject { Record $bad } 'OUTSIDE_PROJECT'
    $bad.source_ref='price.md'; $bad.depends_on=@('missing')
    Reject { Record $bad } 'MEMORY_DEPENDENCY'
    Passed 'No stale branch, unsupported claim, cross-project dependency or outside path'
    Record @{id='H1';key='estimate';kind='FACT';state='CANDIDATE';summary='unsafe assumption';source_ref='price.md'}
    $lesson=@{id='L1';key='rule';kind='EXPERIENCE';state='CANDIDATE';summary='candidate only';source_ref='lesson.md'}
    Record $lesson
    $state = Status
    Assert ($state.memory.pending.id -contains 'L1' -and $state.memory.current.id -notcontains 'H1') 'Candidate leaked into current facts'
    Contract 'T4' 'L1'
    Reject { Relay 'T4' 'DISPATCH' @('L1') } 'MEMORY_BASIS'
    $lesson.id='L2'; $lesson.state='CONFIRMED'; $lesson.supersedes='L1'; $lesson.reason='reviewed'; $lesson.review_ref='review.md'
    Reject { Record $lesson } 'MEMORY_APPROVAL'
    $lesson.approval_ref='approval.md'
    $lesson.retry_when='new fixture available'
    Record $lesson
    Assert ((Status).memory.current.id -contains 'L2') 'Confirmed project lesson missing'
    Assert ((Status).memory.current.retry_when -contains 'new fixture available') 'Retry condition lost'
    Record @{id='L3';key='rule';kind='EXPERIENCE';state='RETIRED';supersedes='L2';reason='stop using';source_ref='updated.md';summary='withdrawn'}
    Assert ((Status).memory.current.id -notcontains 'L2') 'Withdrawn experience still recommended'
    Contract 'T4' 'L2'
    Reject { Relay 'T4' 'DISPATCH' @('L2') -Preview } 'MEMORY_BASIS'
    Record @{id='OLD';key='old';kind='FACT';state='VERIFIED';summary='expired';source_ref='price.md';review_ref='review.md';valid_until='2000-01-01'}
    Record @{id='NEXT';key='next';kind='FACT';state='VERIFIED';summary='another mission';source_ref='price.md';review_ref='review.md';mission_id='M2'}
    $brief = (Status 'MISSION_PLANNER' 1).memory
    Assert ($brief.current.Count -eq 1 -and $brief.omitted_count -gt 0 -and $brief.invalidated.Count -eq 1 -and $brief.invalidated_count -gt 1 -and (Status).memory.invalidated.id -contains 'OLD') 'Budget or expiration check failed'
    Assert ((Status).memory.current.id -notcontains 'NEXT') 'Cross-mission exposure'
    Contract 'T4' 'NEXT'
    Reject { Relay 'T4' 'DISPATCH' @('NEXT') } 'MEMORY_BASIS'
    Passed 'Review and approval protect experience, bounded projections omit guesses and unrelated missions'
    Save "$g/RELAY_STATE.md" "- Current Task: T4"
    Contract 'T4' 'F3'
    Relay 'T4' 'DISPATCH' @('F3')
    foreach ($s in 'ACK','WORKING','HANDOFF','REVIEW') { Relay 'T4' $s }
    Save "$project/other.md" 'changed source'
    $before=(Get-FileHash $log).Hash
    Reject { Relay 'T4' 'PASS' } 'MEMORY_BASIS'
    Assert ((Status).memory.affected_tasks -contains 'T4' -and (Get-FileHash $log).Hash -eq $before) 'Unsafe pass or hidden drift'
    $null = & "$scripts/check-relay.ps1" -ProjectPath $project
    Save "$project/other.md" 'Fixture other'
    Relay 'T4' 'PASS'
    Relay 'T4' 'MISSION_COMPLETE'
    Save "$project/other.md" 'changed after close'
    $state=Status
    Assert ($state.next_owner -eq 'CORE_ARCHITECT' -and $state.stage -eq 'RECHECK_PROJECT_MEMORY') 'Closed mission routed to planner'
    Save "$project/other.md" 'Fixture other'
    Passed 'Closed mission changes go to Core, without reopening prior tasks'
    $requirement=@{id='R1';key='audience';kind='REQUIREMENT';state='CONFIRMED';summary='customers';source_ref='decision.md';approval_ref='approval.md'}
    Record $requirement
    $requirement.id='R2'; $requirement.supersedes='R1'; $requirement.reason='disagreement'; $requirement.state='DISPUTED'
    Record $requirement
    $state=Status
    Assert ($state.memory.invalidated.id -contains 'R2' -and $state.memory.current.id -notcontains 'R1') 'Dispute restored an obsolete requirement'
    Reject { Record @{id='X2';key='guess';kind='FACT';state='VERIFIED';summary='derived';source_ref='.ai-governance/RELAY_STATE.md';review_ref='review.md'} } 'MEMORY_DERIVED_SOURCE'
    Reject { Record @{id='X3';key='unchecked';kind='EXPERIENCE';state='CONFIRMED';summary='unchecked';source_ref='lesson.md';review_ref='review.md';approval_ref='approval.md'} } 'MEMORY_EXPERIENCE_CANDIDATE'
    $oldMission = [IO.File]::ReadAllText((Join-Path $g 'CURRENT_MISSION.md'))
    Save (Join-Path $g 'CURRENT_MISSION.md') '- Mission ID: M2'
    $state=Status
    Assert ($state.stage -eq 'RECONCILE_CURRENT_TASK' -and !$state.memory.current.Count -and !$state.current_task) 'Conflicting mission silently resumed'
    Save (Join-Path $g 'CURRENT_MISSION.md') $oldMission
    Passed 'Disputed requirements, projected notes and conflicting missions cannot resume a task'
    Passed 'Changed evidence prevents a new PASS while historical parsing stays valid'
    Save (Join-Path $g 'RELAY_STATE.md') '- Current Task: T99'
    Save "$project/other.md" 'changed again'
    $state = Status
    Assert ($state.stage -eq 'RECONCILE_CURRENT_TASK' -and !$state.current_task -and !$state.memory.current.Count) 'Conflict concealed by projection'
    $saved=[IO.File]::ReadAllText($index)
    Save $index ($saved+"{broken`n")
    Reject { & "$scripts/validate-governance.ps1" -ProjectPath $project } 'MEMORY'
    Save $index $saved
    Move-Item -LiteralPath $index -Destination "$run/history.jsonl"
    Reject { & "$scripts/init-governance.ps1" -ProjectPath $project } 'MEMORY_HISTORY'
    Assert (!(Test-Path $index)) 'Lost memory was recreated'
    Passed 'Conflicting snapshots and damaged history require recovery'
    # At a task boundary recover only the missing executor, preserving the earlier map in the log.
    Save $map ([IO.File]::ReadAllText($map).Replace('thread-executor-example','thread-replacement'))
    $evt=@{event='ROLE_THREAD_REBOUND';schema_version=2;event_id='binding-change';project_id='local-example';execution_id='binding-change';role_id='BUILD_EXECUTOR';thread_id='thread-replacement';target_handle='thread-replacement';old_thread_id='thread-executor-example';old_target_handle='thread-executor-example';recovery_execution_id='recover-1';evidence_ref='updated.md';evidence='unit-fixture/reference'}
    function Control($item) {
        Save $inputFile ($item|ConvertTo-Json -Compress)
        $null=& "$scripts/add-relay-event.ps1" -ProjectPath $project -EventPath $inputFile -ExpectedLogHash (Get-FileHash $log).Hash
    }
    Move-Item -LiteralPath "$run/history.jsonl" -Destination $index
    Control $evt
    Reject { Relay 'T5' 'DISPATCH' -Preview } 'REBOUND_RECOVERY_REQUIRED'
    $recovery=$bootstrap.Replace('example-project','local-example').Replace('thread-executor-example','thread-replacement').Replace('BOOTSTRAP_','RECOVERY_') -replace 'REPLACE_WITH_REAL_PLATFORM_[A-Z_]+','unit-fixture/reference'
    $seq=0
    foreach ($line in ($recovery -split '\r?\n')) {
        if (!$line.Trim()) {continue}
        $item=$line|ConvertFrom-Json
        if ($item.event -eq 'ROLE_THREAD_CREATED' -and $item.role_id -ne 'BUILD_EXECUTOR') {continue}
        $item.execution_id='recover-1'
        $seq++
        $item | Add-Member event_id "recover-$seq"
        $item | Add-Member schema_version 2
        Control $item
    }
    $null=& "$scripts/check-bootstrap.ps1" -EventsPath $log -RoleMapPath $map -ExecutionId 'recover-1' -Mode Recovery
    $null=& "$scripts/check-relay.ps1" -ProjectPath $project
    $stale=([IO.File]::ReadAllLines($log) | Where-Object { $_ -match '"event":"DISPATCH"' } | Select-Object -First 1) | ConvertFrom-Json
    $stale.PSObject.Properties.Remove('artifact_sha256')
    $stale.event_id='stale-target';$stale.mission_id='M2';$stale.execution_id='fresh'
    Reject { Control $stale } 'RELAY_TARGET_MISMATCH'
    Passed 'Verified local recovery sequence preserves old targets and refuses stale ones'
    $old = Join-Path $run 'legacy'
    $null = New-Item -ItemType Directory -Path $old
    $null = & "$scripts/init-governance.ps1" -ProjectPath $old
    $oldMap = Join-Path $old '.ai-governance/ROLE-MAP.md'
    Save $oldMap ([IO.File]::ReadAllText($oldMap).Replace('PROJECT_MEMORY_SCHEMA: 1',''))
    $oldIndex=Join-Path $old '.ai-governance/PROJECT-MEMORY.jsonl'
    Move-Item -LiteralPath $oldIndex -Destination "$run/empty.jsonl"
    $null = & "$scripts/init-governance.ps1" -ProjectPath $old
    $state = & "$scripts/get-onboarding-status.ps1" -ProjectPath $old -DiscoveryRoots $run -AsJson | ConvertFrom-Json
    Assert ($state.memory.status -eq 'LEGACY_UNINDEXED' -and !(Test-Path $oldIndex)) 'Legacy project silently migrated'
    Passed 'Existing projects preserve identity and opt in separately'
    Write-Output "V1.0.1 project memory: $passed groups passed"
} finally {
    if ([IO.Path]::GetFullPath($run).StartsWith((Join-Path $root '.test-artifacts\memory-')) -and (Test-Path -LiteralPath $run)) {
        Remove-Item -LiteralPath $run -Recurse -Force
    }
}
