[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$ProjectPath = (Get-Location).Path,
    [switch]$Strict,
    # Prospective history for the append writer; never a stored-log attestation.
    [AllowEmptyCollection()][string[]]$EventLines,
    # Only the writer asks for fingerprints of the final prospective event.
    [hashtable]$QualityReceipt,
    [hashtable]$WorkAdvice,
    [switch]$RollingStatus
)

$ErrorActionPreference = 'Stop'

$project = (Resolve-Path -LiteralPath $ProjectPath).Path
$eventsPath = Join-Path (Join-Path $project '.ai-governance') 'RELAY_EVENTS.jsonl'
if (-not (Test-Path -LiteralPath $eventsPath)) { throw "Missing relay events: $eventsPath" }

$contractPath = Join-Path (Join-Path $PSScriptRoot '..\protocols') 'relay-contract.json'
$contract = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $contractPath), [Text.Encoding]::UTF8) | ConvertFrom-Json
$validTransitions = @{}; foreach ($p in $contract.transitions.PSObject.Properties) { $validTransitions[$p.Name] = @($p.Value) }
$actorRules = @{}; foreach ($p in $contract.actors.PSObject.Properties) { $actorRules[$p.Name] = @($p.Value) }
$controlEvents = @($contract.control_events)
. (Join-Path $PSScriptRoot 'role-map-parser.ps1')
. (Join-Path $PSScriptRoot 'project-evidence.ps1')
$mapPath = Join-Path $project '.ai-governance/ROLE-MAP.md'
$registry = $null
$mapText = ''
if (Test-Path -LiteralPath $mapPath -PathType Leaf) {
    $registry = Read-RoleMap $mapPath
    $mapText = [IO.File]::ReadAllText($mapPath, [Text.Encoding]::UTF8)
}
$lines = if ($PSBoundParameters.ContainsKey('EventLines')) { @($EventLines) } else { [IO.File]::ReadAllLines($eventsPath, [Text.Encoding]::UTF8) }
$validationSource = if ($PSBoundParameters.ContainsKey('EventLines')) { 'provided_preview' } else { 'stored_log' }
# New projects/explicit Strict check all events. Legacy projects can upgrade at
# a task boundary without rewriting their earlier unverified history.
$strictMode = [bool]$Strict -or (Get-RoleMapField $mapText 'RELAY_SCHEMA_VERSION') -eq '2'
$roleIds = @{'mission-planner'='MISSION_PLANNER';'build-executor'='BUILD_EXECUTOR';'core-architect'='CORE_ARCHITECT';'external-advisor'='EXTERNAL_ADVISOR'}

function Require-Text([object]$Event, [string]$Property, [int]$Number) {
    if (-not ($Event.PSObject.Properties.Name -contains $Property) -or [string]::IsNullOrWhiteSpace([string]$Event.$Property)) {
        throw "Event $Number missing or empty $Property"
    }
}

function Check-Reference($Event, [string]$Property, [int]$Number, [switch]$TaskArtifact, [switch]$ReturnText) {
    Require-Text $Event $Property $Number
    $ref = [string]$Event.$Property
    $path = Resolve-ProjectEvidence $project $ref $Property
    if ($TaskArtifact) {
        $text = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8)
        if ($Event.artifact_sha256 -and $Event.artifact_sha256 -ne (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash) {
            throw "RELAY_ARTIFACT_CHANGED: $Property at event $Number"
        }
        if ($Event.result_sha256 -and $Event.event -eq 'PASS') {
            $resultPath=Resolve-ProjectEvidence $project (Get-RoleMapField $text 'Core End-to-End Evidence') 'Core End-to-End Evidence'
            if ($Event.result_sha256 -ne (Get-FileHash -LiteralPath $resultPath -Algorithm SHA256).Hash) {
                throw "RELAY_RESULT_CHANGED: event $Number"
            }
        }
        foreach ($field in @('PROJECT_ID','TASK_ID')) {
            $value = Get-RoleMapField $text $field
            if ($value -ne [string]$Event.($field.ToLowerInvariant())) { throw "RELAY_ARTIFACT_CONTEXT_MISMATCH: $Property / $field" }
        }
        if ($Property -eq 'contract_ref') {
            $basis = Get-RoleMapField $text 'MEMORY_REFS'
            if ($basis -or $Event.memory_refs) {
                $expected = @($basis -split '\s*,\s*' | Sort-Object -Unique)
                $actual = @($Event.memory_refs | Sort-Object -Unique)
                if (($expected -join ',') -ne ($actual -join ',')) { throw 'MEMORY_CONTRACT_MISMATCH' }
            }
        }
    }
    # Existence and context establish a local link, never platform authenticity.
    if ($ReturnText) { return $text }
}

. (Join-Path $PSScriptRoot 'rolling-work.ps1')
$pool=New-RollingState
$previous = $null
$active = $null
$count = 0
$formalCount = 0
$controlCount = 0
$completedTasks = 0
$projectIdentity = $null
$closedTasks = @{}
$usedExecutions = @{}
$evidenceLinkedTasks = 0
$legacyFormalEvents = 0
$closedMissions = @{}
$bindingsChecked = $false
$parkedTasks = @{}

# Preserve old untagged logs. For new outcome-linked contracts, compare the
# original dispatch with the latest handoff and the planner's actual PASS record.
$outcome=$null
$outcomeLinkedTasks=0
$criterionTasks=0
. (Join-Path $PSScriptRoot 'review-evidence.ps1')
function Get-OutcomeValue($Text,$Name) {
    $value=Get-RoleMapField $Text $Name
    if (!(Test-ConcreteRoleIdentity $value)) { throw "OUTCOME_FIELD_REQUIRED: $Name" }
    return $value
}

function Read-OutcomeContract($Dispatch,$Text) {
    if ($Dispatch.PSObject.Properties.Name -notcontains 'outcome_id' -and
        $Dispatch.PSObject.Properties.Name -notcontains 'required_delivery_level' -and
        $Text -notmatch '(?im)^[ \t]*Outcome ID[ \t]*:') { return }
    $id=Get-OutcomeValue $Text 'Outcome ID'
    $level=Get-OutcomeValue $Text 'Required Delivery Level'
    if ($id -cne $Dispatch.outcome_id) { throw 'OUTCOME_ID_MISMATCH: contract' }
    if ($level -notin @('IMPLEMENTED','ISOLATED_TESTED','LIVE_CONNECTED','USER_ACCEPTED') -or
        $level -ne $Dispatch.required_delivery_level) { throw 'OUTCOME_LEVEL_MISMATCH: contract' }
    $null=Get-OutcomeValue $Text 'Acceptance Criteria'
    $null=Get-OutcomeValue $Text 'Stop Condition'
    return @{Id=$id;Level=$level}
}

function Confirm-OutcomeLinks($Outcome,$Handoff,$Review) {
    foreach ($record in @($Handoff,$Review)) {
        if ((Get-OutcomeValue $record 'Outcome ID') -cne $Outcome.Id) { throw 'OUTCOME_ID_MISMATCH: handoff or review' }
        $levels=(Get-OutcomeValue $record 'Achieved Delivery Level') -split '\s*,\s*'
        if ($levels -notcontains $Outcome.Level) { throw 'OUTCOME_LEVEL_MISMATCH: required delivery not evidenced' }
    }
    $null=Get-OutcomeValue $Handoff 'Observed Result'
    if ((Get-OutcomeValue $Review 'Required Delivery Level') -ne $Outcome.Level) { throw 'OUTCOME_LEVEL_MISMATCH: review' }
    if ((Get-OutcomeValue $Review 'Decision') -ne 'PASS') { throw 'OUTCOME_REVIEW_NOT_PASS' }
    $ref=Get-OutcomeValue $Review 'Core End-to-End Evidence'
    $null=Resolve-ProjectEvidence $project $ref 'Core End-to-End Evidence'
}

function Check-ParkedResolution($Event, $Task, [int]$Number, [string]$Decision) {
    Check-Reference $Event 'resolution_ref' $Number -TaskArtifact
    $record = [IO.File]::ReadAllText((Join-Path $project $Event.resolution_ref), [Text.Encoding]::UTF8)
    if ($Event.mission_id -ne $Task.MissionId -or (Get-RoleMapField $record 'DECISION') -ne $Decision) {
        throw "PARKED_RESOLUTION_MISMATCH: $($Task.TaskId) requires $Decision in its original Mission"
    }
    if (-not (Get-RoleMapField $record 'HUMAN_DECISION_REF')) { throw 'PARKED_HUMAN_DECISION_REF_REQUIRED' }
}

$history=New-Object System.Collections.Generic.List[object]
foreach ($line in $lines) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $count++
    try {
        if ($line -notmatch '^\s*\{') { throw 'expected event object' }
        $event = $line | ConvertFrom-Json
        if ($null -eq $event -or $event -is [array] -or $event -isnot [pscustomobject]) { throw 'expected event object' }
    } catch { throw "Invalid JSON object at event $count" }
    $history.Add($event)
}

# Reconstruct each prior binding from the latest role map, never by guessing a handle.
# Replaying a local transition cannot establish real delivery or permission.
$bindings=@{}
foreach ($row in $registry.Rows) { $bindings[$row.RoleId]=$row }
for ($i=$history.Count-1; $i -ge 0; $i--) {
    $change=$history[$i]
    if ($change.event -ne 'ROLE_THREAD_REBOUND') { continue }
    $roleId=[string]$change.role_id
    if ($roleId -notin @('MISSION_PLANNER','BUILD_EXECUTOR')) { throw 'REBOUND_ROLE_INVALID' }
    foreach ($field in 'old_thread_id','old_target_handle','thread_id','target_handle','recovery_execution_id','evidence_ref') {
        Require-Text $change $field ($i+1)
    }
    $current=$bindings[$roleId]
    if ($current.BindingStatus -ne 'BOUND' -or $current.ThreadId -ne $change.thread_id -or
        $current.TargetHandle -ne $change.target_handle -or $change.old_thread_id -eq $change.thread_id) {
        throw 'REBOUND_BINDING_CHAIN_INVALID'
    }
    $bindings[$roleId]=[pscustomobject]@{ThreadId=$change.old_thread_id;TargetHandle=$change.old_target_handle;BindingStatus='BOUND'}
}

$count=0
$recovering=$null
foreach ($event in $history) {
    $count++
    if ($recovering -and $event.event -notin @('ROLE_THREAD_CREATED','RECOVERY_HELLO','RECOVERY_ACK')) {
        throw 'REBOUND_RECOVERY_REQUIRED'
    }
    if ($event.event -eq 'ROLE_THREAD_REBOUND') {
        Check-Reference $event 'evidence_ref' $count
        $bindings[$event.role_id]=[pscustomobject]@{ThreadId=$event.thread_id;TargetHandle=$event.target_handle;BindingStatus='BOUND'}
        $recovering=$event.recovery_execution_id
        $replacement=$event
        $creationFound=$false
        $step=0
    } elseif ($recovering -and $event.event -eq 'ROLE_THREAD_CREATED') {
        if ($creationFound -or $step -or $event.execution_id -ne $recovering -or $event.role_id -ne $replacement.role_id -or
            $event.thread_id -ne $replacement.thread_id -or $event.binding_mode -ne 'CREATED_THREAD' -or $event.creation_mode -ne 'ENSURE') {
            throw 'REBOUND_CREATION_INVALID'
        }
        $creationFound=$true
    } elseif ($recovering -and $event.event -in @('RECOVERY_HELLO','RECOVERY_ACK')) {
        $pair=@('CORE_ARCHITECT','MISSION_PLANNER','MISSION_PLANNER','BUILD_EXECUTOR')
        $from=$pair[$step]; $to=$pair[($step -bxor 1)]
        $requiredEvent=@('RECOVERY_HELLO','RECOVERY_ACK')[$step % 2]
        $requiredStatus=@('SENT','RECEIVED_AND_REPLIED')[$step % 2]
        if (!$creationFound -or $event.execution_id -ne $recovering -or $event.task_id -or $event.event -ne $requiredEvent -or
            $event.status -ne $requiredStatus -or $event.role_id -ne $from -or $event.target_role_id -ne $to -or
            $event.thread_id -ne $bindings[$from].ThreadId -or $event.target_thread_id -ne $bindings[$to].ThreadId -or
            $event.target_handle -ne $bindings[$to].TargetHandle) { throw 'REBOUND_RECOVERY_INVALID' }
        $step++
        if ($step -eq 4) { $recovering=$null }
    }
    Require-Text $event 'event' $count
    Require-Text $event 'project_id' $count
    if ($event.PSObject.Properties.Name -contains 'memory_refs') {
        if ($event.event -ne 'DISPATCH' -or $event.memory_refs -isnot [array] -or !$event.memory_refs.Count) { throw 'MEMORY_REFS_REQUIRE_DISPATCH_ARRAY' }
        foreach ($id in $event.memory_refs) {
            if ($id -isnot [string] -or [string]::IsNullOrWhiteSpace($id)) { throw 'MEMORY_REF_ID_REQUIRED' }
        }
    }
    if ($event.rechecks_task_id -and ($event.event -ne 'DISPATCH' -or !$event.memory_refs -or $event.rechecks_task_id -eq $event.task_id)) {
        throw 'MEMORY_RECHECK_TARGET_INVALID'
    }
    if ($null -eq $projectIdentity) { $projectIdentity = [string]$event.project_id }
    if ($event.project_id -ne $projectIdentity) { throw "RELAY_CONTEXT_MISMATCH: project changed at event $count" }
    if ($registry -and $event.project_id -ne $registry.ProjectId) { throw "RELAY_PROJECT_MISMATCH: event $count differs from ROLE-MAP" }

    if ([string]$event.event -in $controlEvents) {
        foreach ($field in @('execution_id','role_id','thread_id','evidence')) { Require-Text $event $field $count }
        if ($event.event -eq 'WORK_LINE') {
            $receipt=$null
            if ($count -eq $history.Count -and $PSBoundParameters.ContainsKey('EventLines')) { $receipt=$QualityReceipt }
            Update-WorkLine $pool $event $bindings $active $previous $registry $project $receipt
        }
        if ($event.event -eq 'MISSION_COMPLETE') {
            if ($previous -ne 'PASS' -or $event.role_id -ne 'MISSION_PLANNER' -or $event.mission_id -ne $active.MissionId -or $closedMissions.ContainsKey([string]$event.mission_id)) { throw 'MISSION_COMPLETION_INVALID: completion requires the current reviewed PASS and a unique Planner report' }
            if (-not $registry) { throw 'MISSION_COMPLETION_REQUIRES_ROLE_MAP' }
            if (@($parkedTasks.Values | Where-Object MissionId -eq $event.mission_id).Count) { throw 'MISSION_HAS_PENDING_PARKED_TASKS' }
            $planner = $bindings['MISSION_PLANNER']
            if ($planner.BindingStatus -ne 'BOUND' -or $event.thread_id -ne $planner.ThreadId) { throw 'RELAY_ROLE_THREAD_MISMATCH: mission completion' }
            Check-Reference $event 'evidence_ref' $count
            $closedMissions[[string]$event.mission_id] = $true
        }
        if ($event.event -eq 'PARKED_TASK_CANCELLED') {
            Require-Text $event 'task_id' $count
            Require-Text $event 'mission_id' $count
            if (-not $parkedTasks.ContainsKey([string]$event.task_id)) { throw 'PARKED_TASK_NOT_FOUND' }
            if (-not $registry -or $event.role_id -ne 'MISSION_PLANNER') { throw 'PARKED_CANCELLATION_REQUIRES_PLANNER' }
            $planner = $bindings['MISSION_PLANNER']
            if ($planner.BindingStatus -ne 'BOUND' -or $event.thread_id -ne $planner.ThreadId) { throw 'RELAY_ROLE_THREAD_MISMATCH: parked cancellation' }
            Check-Reference $event 'evidence_ref' $count
            Check-ParkedResolution $event $parkedTasks[[string]$event.task_id] $count 'CANCELLED'
            $parkedTasks.Remove([string]$event.task_id)
            $closedTasks[[string]$event.task_id] = $true
        }
        $controlCount++
        continue
    }

    $formalCount++
    if ($event.PSObject.Properties.Name -contains 'schema_version') {
        if ([string]$event.schema_version -ne '2') { throw 'UNSUPPORTED_RELAY_SCHEMA' }
        if (-not $strictMode -and $null -ne $previous -and $previous -notin @('PASS','ESCALATE')) { throw 'RELAY_SCHEMA_UPGRADE_REQUIRES_TASK_BOUNDARY' }
        $strictMode = $true
    }
    foreach ($property in @($contract.required_fields)) {
        Require-Text $event $property $count
    }

    $state = [string]$event.status
    if ($state -in 'DISPATCH','HANDOFF' -and @($pool.Lines.Values | Where-Object state -notin 'SERIAL','MERGED').Count) {
        throw 'LINE_WORK_OUTSTANDING'
    }
    if ($state -notin $validTransitions.Keys) { throw "Unknown relay state '$state' at event $count" }
    if ([string]$event.event -ne $state) { throw "EVENT_STATUS_MISMATCH: event=$($event.event), status=$state at event $count" }
    if ($actorRules[$state] -notcontains [string]$event.actor) { throw "Invalid actor '$($event.actor)' for state '$state' at event $count" }
    if ($state -eq 'DISPATCH' -and $closedMissions.ContainsKey([string]$event.mission_id)) { throw 'MISSION_ALREADY_COMPLETED: obtain a new approved Mission instead of manufacturing tasks' }
    if ($registry -and ($event.PSObject.Properties.Name -contains 'thread_id')) {
        $role = @($bindings[$roleIds[[string]$event.actor]])
        if ($role.Count -ne 1 -or $role[0].BindingStatus -ne 'BOUND' -or $event.thread_id -ne $role[0].ThreadId) { throw "RELAY_ROLE_THREAD_MISMATCH: event $count" }
    }
    if ($strictMode) {
        if (-not $registry) { throw 'ROLE_MAP_REQUIRED_FOR_STRICT_RELAY' }
        if (-not $bindingsChecked) {
            $null = & (Join-Path $PSScriptRoot 'check-role-bindings.ps1') -RoleMapPath $mapPath
            $bindingsChecked = $true
        }
        Require-Text $event 'thread_id' $count
        Require-Text $event 'schema_version' $count
        Check-Reference $event 'evidence_ref' $count
        $receipt=$null
        if ($count -eq $history.Count -and $PSBoundParameters.ContainsKey('EventLines')) { $receipt=$QualityReceipt }
        if ($state -eq 'DISPATCH') {
            $taskText=Check-Reference $event 'contract_ref' $count -TaskArtifact -ReturnText
            Set-WorkQueue $pool $taskText $event
            $outcome=Read-OutcomeContract $event $taskText
            $criteria=Read-ReviewCriteria $project $event $taskText $outcome $receipt
            $handoffText=$null
            $reviewEvent=$null
        }
        if ($state -eq 'HANDOFF') {
            $handoffEvent=$event
            $handoffText=Check-Reference $event 'handoff_ref' $count -TaskArtifact -ReturnText
        }
        if ($state -in @('REVIEW','PASS','REWORK')) {
            if ($state -eq 'REVIEW') { $reviewDecision=$null }
            $reviewText=Check-Reference $event 'review_ref' $count -TaskArtifact -ReturnText
            if ($state -eq 'REVIEW') {
                $reviewEvent=$event
                $reviewDecision=Get-RoleMapField $reviewText 'Decision'
                if ($criteria -and $reviewDecision -eq 'PASS') {
                    Confirm-CriterionEvidence $project $event $reviewText $handoffEvent $handoffText $outcome $criteria $receipt
                }
            }
        }
        if ($state -in @('DISPATCH','HANDOFF')) {
            $targetId = if ($state -eq 'DISPATCH') { 'BUILD_EXECUTOR' } else { 'MISSION_PLANNER' }
            $target = $bindings[$targetId]
            Require-Text $event 'target_thread_id' $count; Require-Text $event 'target_handle' $count
            if ($event.target_thread_id -ne $target.ThreadId -or $event.target_handle -ne $target.TargetHandle) { throw "RELAY_TARGET_MISMATCH: event $count" }
        }
        if ($event.PSObject.Properties.Name -contains 'commit_id') {
            if ([string]$event.commit_id -notmatch '^[a-fA-F0-9]{40,64}$') { throw 'INVALID_RELAY_COMMIT' }
            $null = & git -C $project cat-file -e "$($event.commit_id)^{commit}" 2>&1
            if ($LASTEXITCODE -ne 0) { throw 'RELAY_COMMIT_NOT_FOUND' }
        }
    }
    if (-not $strictMode) { $legacyFormalEvents++ }
    if ($previous -eq 'DISPATCH' -and $state -eq 'BLOCKED') { Check-Reference $event 'error_ref' $count }

    if ($null -eq $previous) {
        if ($state -ne 'DISPATCH') { throw "FORMAL_RELAY_MUST_START_WITH_DISPATCH: got $state at event $count" }
    } elseif ($validTransitions[$previous] -notcontains $state) {
        throw "Invalid relay transition $previous -> $state at event $count"
    }

    $context = [pscustomobject]@{
        ProjectId = [string]$event.project_id
        MissionId = [string]$event.mission_id
        TaskId = [string]$event.task_id
        ExecutionId = [string]$event.execution_id
    }
    $startsNewTask = $state -eq 'DISPATCH' -and $previous -in @($null, 'PASS', 'ESCALATE')
    if ($startsNewTask) {
        if ($closedMissions.ContainsKey($context.MissionId)) { throw 'MISSION_ALREADY_COMPLETED: obtain a new approved Mission instead of manufacturing tasks' }
        if ($closedTasks.ContainsKey($context.TaskId)) { throw "TASK_ALREADY_COMPLETED: $($context.TaskId); a completed TASK must not be silently reopened" }
        if ($usedExecutions.ContainsKey($context.ExecutionId)) { throw "EXECUTION_ALREADY_USED: $($context.ExecutionId); retries and new tasks need a distinct execution" }
        $hasResolution = -not [string]::IsNullOrWhiteSpace([string]$event.resolution_ref)
        $hasParked = -not [string]::IsNullOrWhiteSpace([string]$event.parked_ref)
        if ($parkedTasks.Count -and $context.MissionId -ne $active.MissionId) { throw 'MISSION_HAS_PENDING_PARKED_TASKS' }
        if ($hasParked -and $previous -ne 'ESCALATE') { throw 'PARKING_REQUIRES_ESCALATE' }
        if ($hasParked -and $hasResolution) { throw 'PARK_OR_RESOLVE_REQUIRED: record one transition at a time' }
        if ($parkedTasks.ContainsKey($context.TaskId)) {
            if ($previous -eq 'ESCALATE') { throw 'RESOLVE_CURRENT_ESCALATION_FIRST' }
            if (-not $hasResolution) { throw "PARKED_TASK_REQUIRES_RESOLUTION: $($context.TaskId)" }
            Check-ParkedResolution $event $parkedTasks[$context.TaskId] $count 'APPROVED'
            $parkedTasks.Remove($context.TaskId)
        }
        if ($previous -eq 'ESCALATE') {
            if (-not $hasResolution -and -not $hasParked) {
                throw "Event $count missing or empty resolution_ref (or parked_ref for park-and-pivot)"
            }
            if ($hasParked -and -not $hasResolution) {
                Require-Text $event 'parked_task_id' $count
                if ([string]$event.parked_task_id -ne $active.TaskId) {
                    throw "PARKED_TASK_MISMATCH: expected $($active.TaskId), got $($event.parked_task_id) at event $count"
                }
                if ($context.TaskId -eq $active.TaskId) {
                    throw "PARKED_TASK_CANNOT_SELF_DISPATCH: $($context.TaskId) requires resolution_ref to resume"
                }
                if ($context.MissionId -ne $active.MissionId) { throw 'PARKED_MISSION_MISMATCH' }
                Check-Reference $event 'parked_ref' $count
                $queuePath = Join-Path $project '.ai-governance/PENDING-HUMAN-APPROVALS.md'
                if ([IO.Path]::GetFullPath((Join-Path $project $event.parked_ref)) -ne $queuePath) { throw 'PARKED_QUEUE_REQUIRED' }
                $queue = [IO.File]::ReadAllText($queuePath, [Text.Encoding]::UTF8)
                $taskPattern = [regex]::Escape($active.TaskId)
                if ($queue -notmatch "(?m)^\|\s*[^|\r\n]+\|\s*$taskPattern\s*\|") { throw 'PARKED_TASK_NOT_REGISTERED' }
                $parkedTasks[$active.TaskId] = $active
            }
        }
        $usedExecutions[$context.ExecutionId] = $true
        $active = $context
    } else {
        foreach ($field in @('ProjectId', 'MissionId', 'TaskId', 'ExecutionId')) {
            if ($context.$field -ne $active.$field) {
                throw "RELAY_CONTEXT_MISMATCH: $field changed from '$($active.$field)' to '$($context.$field)' at event $count"
            }
        }
    }

    if ($state -eq 'PASS') {
        if ($criteria) {
            if ($reviewDecision -ne 'PASS' -or $reviewEvent.review_ref -cne $event.review_ref -or
                $reviewEvent.thread_id -cne $event.thread_id) { throw 'QUALITY_REVIEW_MISMATCH' }
            $criterionTasks++
        }
        if ($outcome) {
            Confirm-OutcomeLinks $outcome $handoffText $reviewText
            $outcomeLinkedTasks++
        }
        if ($reviewDecision -in @('REWORK','BLOCKED','ESCALATE','FAIL')) { throw 'REVIEW_DECISION_CONFLICT' }
        $completedTasks++; $closedTasks[$context.TaskId] = $true
        if ($strictMode) { $evidenceLinkedTasks++ }
    }
    if ($state -eq 'WORKING') { $pool.FormalRepair=($previous -eq 'REWORK') }
    $previous = $state
}

# Only the writer receives this advice. It reports it after a successful append, never on dedup/preview.
if ($null -ne $WorkAdvice -and $pool.Lines.Count -and $previous -eq 'WORKING' -and !$recovering) {
    $WorkAdvice.next=Get-NextLine $pool
}
if ($RollingStatus) {
    Get-RollingStatus $pool $previous $recovering
    return
}
if ($count -eq 0) {
    Write-Output "Relay validation: PASS (empty initial log; no formal relay or control event has occurred; validation_source=$validationSource)"
    return
}
if ($formalCount -eq 0) {
    Write-Output "Relay validation: PASS (structure valid; $controlCount control events; formal relay not started; validation_source=$validationSource)"
    return
}

$completion = if ($previous -eq 'PASS' -and -not $parkedTasks.Count) { 'true' } else { 'false' }
$waiting = if ($previous -eq 'DISPATCH') { '; runtime_state=WAITING_ACK' } else { '' }
$evidenceStatus = if ($legacyFormalEvents -eq 0) { 'LOCAL_LINKS_VALID' } else { 'LEGACY_EVIDENCE_GAP' }
Write-Output "Relay validation: PASS (structure valid; events=$count; formal_events=$formalCount; completed_tasks=0; declared_tasks=$completedTasks; evidence_linked_tasks=$evidenceLinkedTasks; outcome_linked_tasks=$outcomeLinkedTasks; criterion_reviewed_tasks=$criterionTasks; without_criterion_review=$($completedTasks-$criterionTasks); pending_parked_tasks=$($parkedTasks.Count); evidence_status=$evidenceStatus; platform_attestation=false; final_state=$previous; structural_completion=$completion$waiting; validation_source=$validationSource)"
