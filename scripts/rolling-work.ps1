# Rebuild work lines from the same locked relay stream. No agent calls or polling.
function New-RollingState {
    @{Grant=$null; Workers=[ordered]@{}; Lines=[ordered]@{}; Seen=@{}; GrantId=''; Enabled=$false}
}

function Get-LineFiles($Files) {
    if ($Files -isnot [array] -or !$Files.Count) { throw 'LINE_FILES_REQUIRED' }
    $paths=@{}
    foreach ($name in $Files) {
        if ($name -isnot [string]) { throw 'LINE_PATH_INVALID' }
        $f=$name.Replace('\','/')
        if ($f -match '(^/|//|/$|[:*?"<>|]|(^|/)(\.git|\.ai-governance)(/|$)|[. ](/|$))' -or !$f.Trim()) { throw 'LINE_PATH_INVALID' }
        if ($paths.ContainsKey($f)) { throw 'LINE_DUPLICATE_PATH' }
        $paths[$f]=$true
        $f
    }
}

function Set-WorkQueue($Pool,$Text,$Dispatch) {
    $Pool.Lines=[ordered]@{}
    $Pool.Enabled=$false
    $raw=Get-RoleMapField $Text 'Work Queue JSON'
    $grant=Get-RoleMapField $Text 'Parallel Grant'
    if (!$raw -and (!$grant -or $grant -eq 'OFF')) { return }
    if (!$Pool.Grant -or $grant -cne $Pool.GrantId -or
        ($Pool.Grant.scope -eq 'TASK' -and $Dispatch.task_id -cne $Pool.Grant.task_id)) { throw 'LINE_GRANT_REQUIRED' }
    if ($raw -notmatch '^\[') { throw 'LINE_QUEUE_REQUIRED' }
    foreach ($item in ($raw | ConvertFrom-Json)) {
        if ($item.id -isnot [string] -or $item.id -notmatch '^[a-z0-9_-]+$' -or $Pool.Lines.Contains($item.id) -or
            $item.goal -isnot [string] -or !$item.goal.Trim() -or $item.after -isnot [array]) { throw 'LINE_QUEUE_INVALID' }
        # Dependencies point backwards. The contract is already in priority order.
        foreach ($dep in $item.after) {
            if ($dep -isnot [string] -or !$Pool.Lines.Contains($dep)) { throw 'LINE_DEPENDENCY_INVALID' }
        }
        $Pool.Lines[$item.id]=@{id=$item.id;goal=$item.goal;files=@(Get-LineFiles $item.files);after=$item.after
            state='READY';worker='';attempt='';author='';repair=$false;receipt=''}
    }
    if (!$Pool.Lines.Count) { throw 'LINE_QUEUE_REQUIRED' }
    $Pool.Enabled=$true
}

function Get-NextLine($Pool) {
    if (!$Pool.Enabled -or !$Pool.Grant) { return }
    $taken=@{}
    $reserved=0
    foreach ($line in $Pool.Lines.Values) {
        if ($line.state -in 'RESERVED','RUNNING','REVIEW','ACCEPTED') {
            foreach ($f in $line.files) { $taken[$f]=$true }
        }
        if ($line.state -eq 'RESERVED' -and $line.worker -eq 'NEW') { $reserved++ }
    }
    $idle=@($Pool.Workers.Keys | Where-Object { $Pool.Workers[$_] -eq 'IDLE' })
    foreach ($repair in $true,$false) {
        foreach ($line in $Pool.Lines.Values) {
            if ($line.state -ne 'READY' -or $line.repair -ne $repair) { continue }
            if (@($line.after | Where-Object { $Pool.Lines[$_].state -ne 'MERGED' }).Count) { continue }
            if (@($line.files | Where-Object { $taken.ContainsKey($_) }).Count) { continue }
            if ($repair -and $Pool.Workers.Contains($line.author)) {
                if ($Pool.Workers[$line.author] -ne 'IDLE') { continue }
                $worker=$line.author
            } elseif ($idle.Count) { $worker=$idle[0] }
            elseif (($Pool.Workers.Count+$reserved) -lt $Pool.Grant.max_workers) { $worker='NEW' }
            else { continue }
            return @{line_id=$line.id;worker_id=$worker;goal=$line.goal;files=$line.files;repair=$repair
                model=$Pool.Grant.model;effort=$Pool.Grant.effort;grant_id=$Pool.GrantId}
        }
    }
}

function Update-WorkLine($Pool,$E,$Bindings,$ActiveTask,$Phase,$Registry,$Root,$Receipt) {
    $op=$E.action
    foreach ($key in 'action','role_id','thread_id','evidence_ref','execution_id') {
        if ($E.$key -isnot [string] -or !$E.$key.Trim()) { throw 'LINE_FIELD_INVALID' }
    }
    $role=switch ($op) {
        {$_ -in 'GRANT','REVOKE'} { 'CORE_ARCHITECT' }
        {$_ -in 'ACCEPT','RETURN','UNBLOCK','SERIAL','REOPEN'} { 'MISSION_PLANNER' }
        {$_ -in 'RESERVE','SENT','DELIVER','MERGE','BLOCK','LOST','RETIRE'} { 'BUILD_EXECUTOR' }
        default { throw 'LINE_ACTION_INVALID' }
    }
    $who=$Bindings[$role]
    if (!$Registry -or $Registry.ProjectPath -ne $Root -or $E.role_id -ne $role -or
        $who.BindingStatus -ne 'BOUND' -or $E.thread_id -cne $who.ThreadId) { throw 'LINE_BINDING_INVALID' }
    if ($E.schema_version -ne 2 -or $E.event_id -isnot [string] -or !$E.event_id.Trim() -or $Pool.Seen[$E.event_id]) {
        throw 'LINE_EVENT_ID_INVALID'
    }
    $Pool.Seen[$E.event_id]=$true
    $path=Resolve-ProjectEvidence $Root $E.evidence_ref 'work line'
    $digest=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    if ($null -ne $Receipt) { $Receipt.line_sha256=$digest }
    elseif ($E.line_sha256 -ne $digest) { throw 'LINE_EVIDENCE_CHANGED' }
    if ($op -eq 'GRANT') {
        if ($Pool.Workers.Count -or @($Pool.Lines.Values | Where-Object state -notin 'MERGED','SERIAL').Count) { throw 'LINE_DRAIN_FIRST' }
        $g=[IO.File]::ReadAllText($path)|ConvertFrom-Json
        foreach ($key in 'scope','project_id','project_path') {
            if ($g.$key -isnot [string]) { throw 'LINE_GRANT_INVALID' }
        }
        if ($g -isnot [pscustomobject] -or $g.project_id -cne $Registry.ProjectId -or $g.project_path -ne $Root -or
            $g.scope -notin 'PROJECT','TASK' -or ($g.scope -eq 'TASK' -and ($g.task_id -isnot [string] -or !$g.task_id.Trim())) -or
            ($g.max_workers -isnot [int] -and $g.max_workers -isnot [long]) -or $g.max_workers -lt 1) { throw 'LINE_GRANT_INVALID' }
        foreach ($key in 'human_ref','model','effort') {
            if ($g.$key -isnot [string] -or !(Test-ConcreteRoleIdentity $g.$key)) { throw 'LINE_GRANT_INVALID' }
        }
        $Pool.Grant=$g
        $Pool.GrantId=$E.event_id
        $Pool.Enabled=$false
        return
    }
    if ($op -eq 'REVOKE') { $Pool.Grant=$null; $Pool.GrantId=''; $Pool.Enabled=$false; return }
    $worker=$E.worker_id
    if ($op -eq 'RETIRE') {
        if ($worker -isnot [string] -or $Pool.Workers[$worker] -ne 'IDLE') { throw 'LINE_WORKER_NOT_IDLE' }
        $Pool.Workers.Remove($worker)
        return
    }
    if ($op -in 'SENT','DELIVER','BLOCK','LOST' -and $worker -isnot [string]) { throw 'LINE_WORKER_INVALID' }
    if (!$ActiveTask -or $E.mission_id -cne $ActiveTask.MissionId -or $E.task_id -cne $ActiveTask.TaskId -or
        $E.execution_id -cne $ActiveTask.ExecutionId -or !$Pool.Lines.Count) { throw 'LINE_CONTEXT_MISMATCH' }
    if ($Phase -ne 'WORKING' -and !($Phase -in 'BLOCKED','ESCALATE' -and $op -in 'LOST','DELIVER','SERIAL','BLOCK')) {
        throw 'LINE_OUTSIDE_WORK'
    }
    if ($op -eq 'SERIAL') {
        if (@($Pool.Lines.Values | Where-Object state -in 'RESERVED','RUNNING','REVIEW','ACCEPTED').Count) { throw 'LINE_DRAIN_FIRST' }
        $Pool.Enabled=$false
        foreach ($item in $Pool.Lines.Values) { if ($item.state -ne 'MERGED') { $item.state='SERIAL' } }
        return
    }
    if ($E.line_id -isnot [string] -or !$Pool.Lines.Contains($E.line_id)) { throw 'LINE_UNKNOWN' }
    $line=$Pool.Lines[$E.line_id]
    if ($op -eq 'RESERVE') {
        $next=Get-NextLine $Pool
        if ($E.model -isnot [string] -or $E.effort -isnot [string] -or $E.grant_id -isnot [string]) { throw 'LINE_GRANT_INVALID' }
        if (!$next -or $next.line_id -cne $E.line_id -or $worker -isnot [string] -or $worker -cne $next.worker_id -or
            $E.grant_id -cne $next.grant_id -or $E.model -cne $next.model -or $E.effort -cne $next.effort) { throw 'LINE_NOT_DISPATCHABLE' }
        $line.attempt=$E.event_id
        $line.worker=$worker
        $line.state='RESERVED'
        if ($worker -ne 'NEW') { $Pool.Workers[$worker]='BUSY' }
        return
    }
    if ($E.attempt_id -isnot [string] -or !$line.attempt -or $E.attempt_id -cne $line.attempt) { throw 'LINE_STALE_ATTEMPT' }
    $required=@{SENT='RESERVED';DELIVER='RUNNING';BLOCK='RUNNING';UNBLOCK='BLOCKED';ACCEPT='REVIEW'
        RETURN='REVIEW';MERGE='ACCEPTED';REOPEN='MERGED';LOST=@('RESERVED','RUNNING')}
    if ($line.state -notin $required[$op]) { throw 'LINE_STATE_INVALID' }
    if ($op -eq 'REOPEN' -and !$Pool.FormalRepair) { throw 'LINE_REWORK_REQUIRED' }
    if ($op -eq 'SENT') {
        if (!$Pool.Enabled -or $worker -isnot [string] -or !(Test-ConcreteRoleIdentity $worker) -or $worker -eq 'NEW' -or
            $worker -in @($Bindings.Values | ForEach-Object { $_.ThreadId; $_.TargetHandle })) { throw 'LINE_WORKER_INVALID' }
        if ($line.worker -eq 'NEW') {
            if ($Pool.Workers.Contains($worker)) { throw 'LINE_WORKER_BUSY' }
        } elseif ($worker -cne $line.worker) { throw 'LINE_WORKER_MISMATCH' }
        $line.worker=$worker
        $Pool.Workers[$worker]='BUSY'
        $line.state='RUNNING'
        return
    }
    if ($op -in 'DELIVER','BLOCK','LOST') {
        if ($worker -cne $line.worker) { throw 'LINE_WORKER_MISMATCH' }
        if ($op -eq 'LOST') {
            $Pool.Workers.Remove($worker)
            $line.state='READY'
            return
        }
        $Pool.Workers[$worker]='IDLE'
        if ($op -eq 'BLOCK') { $line.state='BLOCKED'; return }
        foreach ($f in (Get-LineFiles $E.files)) {
            if ($f -notin $line.files) { throw 'LINE_SCOPE_EXCEEDED' }
        }
        $line.author=$worker
        $line.receipt=$E.evidence_ref
        $line.state='REVIEW'
        return
    }
    if ($op -in 'ACCEPT','RETURN','MERGE' -and $E.evidence_ref -eq $line.receipt) { throw 'LINE_SEPARATE_EVIDENCE_REQUIRED' }
    if ($op -in 'RETURN','REOPEN') {
        if ($op -eq 'REOPEN' -and @($Pool.Lines.Values | Where-Object { $_.state -ne 'READY' -and $_.after -contains $line.id }).Count) {
            throw 'LINE_RECHECK_DEPENDENTS'
        }
        $line.repair=$true
        $line.state='READY'
    } elseif ($op -eq 'ACCEPT') { $line.state='ACCEPTED' }
    elseif ($op -eq 'MERGE') { $line.state='MERGED' }
    else { $line.state='READY' }
}

function Get-RollingStatus($Pool,$Phase,$Recovering) {
    $next=$null
    if ($Phase -eq 'WORKING' -and !$Recovering) {
        $next=Get-NextLine $Pool
        if (!$next) { $next=$null }
    }
    $lines=@($Pool.Lines.Values)
    [ordered]@{platform_attestation=$false;grant_id=$Pool.GrantId;status=$Phase
        next=$next;workers=$Pool.Workers;lines=$lines
        idle=@($Pool.Workers.Keys | Where-Object { $Pool.Workers[$_] -eq 'IDLE' })
        blocked=@($lines | Where-Object state -eq 'BLOCKED' | ForEach-Object id)
        dependencies_cleared=@(foreach ($line in $lines) {
            if ($line.after.Count -and $line.state -eq 'READY' -and !@($line.after | Where-Object { $Pool.Lines[$_].state -ne 'MERGED' }).Count) { $line.id }
        })
        pending_review=@($lines | Where-Object state -eq 'REVIEW' | ForEach-Object id)
        pending_merge=@($lines | Where-Object state -eq 'ACCEPTED' | ForEach-Object id)
        reconcile_send=@($lines | Where-Object state -eq 'RESERVED' | ForEach-Object id)
        ready_to_refill=[bool]$next
    } | ConvertTo-Json -Depth 9
}
