# Budgeted, read-only projection. Never write its output back as evidence or authorization.
. (Join-Path $PSScriptRoot 'project-memory.ps1')

function Read-CurrentFields($Path,$Names) {
    $data=[ordered]@{}
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        foreach ($line in [IO.File]::ReadAllLines($Path,[Text.Encoding]::UTF8)) {
            if ($line -match '^##\s') { break }
            if ($line -match '^\s*-\s*([^:]+):\s*(.*)$' -and $Names -contains $Matches[1]) {
                $key=$Matches[1].ToLowerInvariant().Replace(' ','_')
                $value=Remove-RoleMapCodeTicks $Matches[2]
                if (Test-ConcreteRoleIdentity $value) { $data[$key]=$value }
            }
        }
    }
    return $data
}

function Get-ProjectContext($Project,$Events,$State,$Role,$Limit,$MemoryId) {
    $memory=Read-ProjectMemory -Project $Project
    $context=[ordered]@{
        status=$(if($memory.Indexed){'LOCAL_REFERENCES_ONLY'}else{'LEGACY_UNINDEXED'})
        role=$Role; authority_granted=$false; current=@(); pending=@(); invalidated=@()
        affected_tasks=@(); omitted_count=0
    }
    # Do not pick a mission or task from conflicting sources, or during bootstrap.
    if ($State.stage -notin @('RESUME_PROJECT','RESUME_RELAY','REVIEW_MISSION','RECONCILE_ACTIVE_PROJECT','REVIEW_PROJECT_EXCEPTION')) {
        return $context
    }
    $dir=Join-Path $Project '.ai-governance'
    $phase=Read-CurrentFields (Join-Path $dir 'CURRENT_PHASE.md') @('Phase ID','Phase Goal','Current Gate','Last Gate Result','Current Mission')
    $mission=Read-CurrentFields (Join-Path $dir 'CURRENT_MISSION.md') @('Mission ID','Goal','Scope','Out of Scope','Completion Standard','Escalation Conditions','Target Gate','User Outcome','Open Assumptions','Stop Condition')
    $snapshot=Read-CurrentFields (Join-Path $dir 'RELAY_STATE.md') @('Current Mission','Current Task','Current Owner','Current Status','Next Expected Action','Review Owner','Log Coverage / Gaps')
    $missionId = if ($State.current_mission) { $State.current_mission } else { $mission.mission_id }
    if (($phase.current_mission -and $missionId -and $phase.current_mission -ne $missionId) -or
        ($mission.mission_id -and $mission.mission_id -ne $missionId) -or
        ($snapshot.current_mission -and $missionId -and $snapshot.current_mission -ne $missionId)) {
        $context.status='MISSION_CONFLICT'
        return $context
    }
    $context.phase=$phase
    $context.mission=$mission
    $context.snapshot_unverified=$snapshot
    $context.required_reads=@('PROJECT-STARTUP-SUMMARY.md','DECISIONS.md','ARCHITECTURE-NO-GO.md','PENDING-HUMAN-APPROVALS.md')
    $impact=Get-MemoryImpact $memory $Events
    $task=[string]$State.current_task
    $dispatch=$impact.Tasks[$task]
    $context.contract_ref=$dispatch.contract_ref
    if ($dispatch.outcome_id) {
        $context.outcome_id=$dispatch.outcome_id
        $context.required_delivery_level=$dispatch.required_delivery_level
    }
    $taskOnly=$Role -in @('BUILD_EXECUTOR','EXTERNAL_ADVISOR')
    $affected=@($impact.Affected.Keys | Where-Object { !$taskOnly -or $_ -eq $task } | Sort-Object @{Expression={$_ -ne $task}}, {$_})
    $context.affected_count=$affected.Count
    $context.affected_tasks=@($affected | Select-Object -First $Limit)
    $context.affected_inputs=@{}
    $context.affected_basis=@{}
    foreach ($id in $context.affected_tasks) {
        $context.affected_basis[$id]=$impact.Affected[$id]
        $context.affected_inputs[$id]=$impact.Causes[$id]
    }
    $context.mission_recheck_required=[bool]($missionId -and $impact.Pending.Values -contains $missionId)
    $context.basis_ids=@(foreach ($id in $dispatch.memory_refs) { $id })
    $context.unindexed_dispatch_count=@($Events | Where-Object { $_.event -eq 'DISPATCH' -and !$_.memory_refs }).Count
    $linked=Get-MemoryAncestors $memory $context.basis_ids
    # Show provenance on demand. Inactive text and unrelated tasks stay out of the projection.
    if ($MemoryId) {
        $item=$memory.ById[$MemoryId]
        $context.trace=@{status='NOT_IN_SCOPE_OR_UNKNOWN'}
        if ($item -and (!$item.mission_id -or $item.mission_id -eq $missionId) -and (!$taskOnly -or $linked.ContainsKey($MemoryId))) {
            $uses=@(foreach ($e in $Events) {
                if ($e.event -ne 'DISPATCH' -or !$e.memory_refs -or ($taskOnly -and $e.task_id -ne $task)) { continue }
                if ((Get-MemoryAncestors $memory $e.memory_refs).ContainsKey($MemoryId)) { $e.task_id }
            })
            $context.trace=[ordered]@{
                status=$(if ($memory.Issues[$MemoryId]) { $memory.Issues[$MemoryId] } else { 'CURRENT' })
                record=($item | Select-Object id,key,kind,mission_id,source_ref,review_ref,approval_ref,recorded_utc,depends_on,supersedes,valid_until)
                linked_tasks=@($uses | Sort-Object -Unique | Select-Object -First $Limit)
                dispatch_count=$uses.Count
            }
        }
    }
    $relevant=@(foreach ($r in $memory.Rows) {
        if ($r.mission_id -and $r.mission_id -ne $missionId) { continue }
        if ($taskOnly -and !$linked.ContainsKey($r.id)) { continue }
        if ($memory.Issues.ContainsKey($r.id)) {
            $why=$memory.Issues[$r.id]
            if ($why -eq 'CANDIDATE') {
                $context.pending+=@{id=$r.id; key=$r.key; kind=$r.kind; source_ref=$r.source_ref}
            } elseif ($why -notlike 'SUPERSEDED:*' -or $linked.ContainsKey($r.id)) {
                $context.invalidated+=@{id=$r.id; key=$r.key; reason=$why}
            }
            continue
        }
        $priority=if ($context.basis_ids -contains $r.id) {0} elseif ($linked.ContainsKey($r.id)) {1} elseif ($r.kind -in @('DECISION','REQUIREMENT')) {2} else {3}
        [pscustomobject]@{priority=$priority;id=$r.id;row=$r}
    })
    foreach ($field in @('pending','invalidated')) {
        $context[$field + '_count']=$context[$field].Count
        $context[$field]=@($context[$field] | Sort-Object @{Expression={!$linked.ContainsKey($_.id)}},{$_.id} | Select-Object -First $Limit)
    }
    $context.omitted_count=[Math]::Max(0,$relevant.Count-$Limit)
    $context.current=@($relevant | Sort-Object priority,id | Select-Object -First $Limit | ForEach-Object {
        $_.row | Select-Object id,key,kind,state,summary,source_ref,review_ref,approval_ref,valid_until,depends_on,supersedes,reason,retry_when
    })
    return $context
}

# Read the current snapshot, not task IDs mentioned in its historical sections.
# Legacy prose is only a candidate for reconciliation, never authenticated state.
function Read-TaskSnapshot([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    $text = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
    $text=($text -split '(?m)^##\s',2)[0]
    $fields = [regex]::Matches($text, '(?im)^\s*(?:-\s*)?(?:Current Task|TASK_ID)\s*:\s*`?([^`\r\n]+)')
    $ids = @($fields | ForEach-Object { $_.Groups[1].Value.Trim() } | Where-Object { Test-ConcreteRoleIdentity $_ } | Select-Object -Unique)
    $format = 'explicit_field'
    if (-not $fields.Count) {
        $first = @($text -split '\r?\n' | Where-Object { $_.Trim() -and $_ -notmatch '^\s*#' } | Select-Object -First 1)
        $ids = @([regex]::Matches(($first -join ''), '\b(?:TASK-\d+|[A-Z][A-Z0-9]*(?:-[A-Z0-9]+)*-T\d+)\b') | ForEach-Object Value | Select-Object -Unique)
        $format = 'legacy_first_line'
    }
    [pscustomobject]@{file=(Split-Path -Leaf $Path);task_ids=@($ids);format=$format;authenticated=$false}
}
