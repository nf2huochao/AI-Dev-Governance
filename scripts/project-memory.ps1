# The index only links project evidence. It cannot authenticate a person, a review or a platform.
. (Join-Path $PSScriptRoot 'role-map-parser.ps1')
. (Join-Path $PSScriptRoot 'project-evidence.ps1')

function Get-MemoryFile([string]$Project) {
    $dir = Join-Path $Project '.ai-governance'
    $map = Read-RoleMap (Join-Path $dir 'ROLE-MAP.md')
    if (!$map.ProjectPath -or [IO.Path]::GetFullPath($map.ProjectPath).TrimEnd('\','/') -ne $Project.TrimEnd('\','/')) {
        throw 'MEMORY_PROJECT_PATH_CONFLICT'
    }
    $file = Join-Path $dir 'PROJECT-MEMORY.jsonl'
    if (!$map.MemorySchema -and !(Test-Path -LiteralPath $file)) { return }
    if ($map.MemorySchema -ne '1') { throw 'MEMORY_SCHEMA_REQUIRED: check the project version before migration' }
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw 'MEMORY_HISTORY_RECOVERY_REQUIRED' }
    foreach ($path in @($dir,$file)) {
        if ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'MEMORY_LINK_FORBIDDEN' }
    }
    [pscustomobject]@{Path=$file; ProjectId=$map.ProjectId}
}

function Get-MemoryEvidenceHash($Project,$Ref,$Field,$Cache) {
    if ($Ref -isnot [string]) { throw "MEMORY_REFERENCE_REQUIRED: $Field" }
    if (!$Cache.ContainsKey($Ref)) {
        $path = Resolve-ProjectEvidence $Project $Ref $Field
        if ((Split-Path -Leaf $path) -in @('PROJECT-MEMORY.jsonl','RELAY_STATE.md','PROJECT-INDEX.md','CURRENT_TASK.md')) {
            throw "MEMORY_DERIVED_SOURCE: $Field"
        }
        $Cache[$Ref] = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    }
    $Cache[$Ref]
}

function Assert-MemoryEntry($Row,$ProjectId,$ById,$Latest) {
    if ($Row.project_id -cne $ProjectId) { throw 'MEMORY_PROJECT_MISMATCH' }
    foreach ($field in @('id','key')) {
        if ($Row.$field -isnot [string] -or $Row.$field -notmatch '^[\p{L}\p{N}][\p{L}\p{N}._-]{0,79}$') { throw "MEMORY_ID_INVALID: $field" }
    }
    if ($ById.ContainsKey($Row.id)) { throw "MEMORY_DUPLICATE_ID: $($Row.id)" }
    if ($Row.kind -notin @('REQUIREMENT','DECISION','FACT','EXPERIENCE')) { throw 'MEMORY_KIND_INVALID' }
    if ($Row.summary -isnot [string] -or !$Row.summary.Trim() -or $Row.summary -match '[\r\n]' -or $Row.summary.Length -gt 240) { throw 'MEMORY_SUMMARY_REQUIRED' }
    if ($Row.mission_id -and ($Row.mission_id -isnot [string] -or !$Row.mission_id.Trim())) { throw 'MEMORY_MISSION_INVALID' }
    if ($Row.valid_until) { $null = [datetime]::ParseExact($Row.valid_until,'yyyy-MM-dd',[cultureinfo]::InvariantCulture) }
    if (!$Row.source_ref) { throw 'MEMORY_SOURCE_REQUIRED' }
    $previous = $Latest[$Row.key]
    if ($previous -or $Row.supersedes) {
        if (!$previous -or $previous.id -ne $Row.supersedes -or $previous.kind -ne $Row.kind -or
            [string]$previous.mission_id -ne [string]$Row.mission_id) { throw "MEMORY_SUPERSESSION_CONFLICT: $($Row.key)" }
        if ([string]::IsNullOrWhiteSpace($Row.reason)) { throw 'MEMORY_REASON_REQUIRED' }
        if ($Row.state -eq 'CANDIDATE') { throw 'MEMORY_CANDIDATE_CANNOT_REPLACE' }
    }
    if ($Row.state -in @('DISPUTED','RETIRED') -and !$previous) { throw 'MEMORY_SUPERSESSION_REQUIRED' }
    if ($Row.state -notin @('CANDIDATE','DISPUTED','RETIRED')) {
        $expected = if ($Row.kind -eq 'FACT') { 'VERIFIED' } else { 'CONFIRMED' }
        if ($Row.state -ne $expected) { throw 'MEMORY_STATE_INVALID' }
        if ($Row.kind -in @('FACT','EXPERIENCE') -and !$Row.review_ref) { throw 'MEMORY_REVIEW_REQUIRED' }
        if ($Row.kind -ne 'FACT' -and !$Row.approval_ref) { throw 'MEMORY_APPROVAL_REQUIRED' }
        if ($Row.kind -eq 'EXPERIENCE' -and !$previous) { throw 'MEMORY_EXPERIENCE_CANDIDATE_REQUIRED' }
    }
    if ($null -ne $Row.depends_on -and $Row.depends_on -isnot [array]) { throw 'MEMORY_DEPENDENCY_ARRAY_REQUIRED' }
    # Only backward edges are legal, so one pass can propagate invalidation.
    foreach ($id in $Row.depends_on) {
        $dep = $ById[[string]$id]
        if (!$dep -or $dep.key -eq $Row.key -or ($dep.mission_id -and $dep.mission_id -ne $Row.mission_id)) {
            throw "MEMORY_DEPENDENCY_INVALID: $id"
        }
    }
}

function Read-ProjectMemory([string]$Project, $File=(Get-MemoryFile $Project), [string[]]$Lines, $Append) {
    $byId=@{}; $latest=@{}; $cache=@{}
    $rows = New-Object 'System.Collections.Generic.List[object]'
    if ($File -and !$PSBoundParameters.ContainsKey('Lines')) { $Lines = [IO.File]::ReadAllLines($File.Path,[Text.Encoding]::UTF8) }
    foreach ($line in $Lines) {
        if (!$line.Trim()) { continue }
        try {
            if ($line -notmatch '^\s*\{') { throw 'expected object' }
            $row = $line | ConvertFrom-Json
            Assert-MemoryEntry $row $File.ProjectId $byId $latest
            $rows.Add($row)
            $byId[$row.id]=$latest[$row.key]=$row
        } catch { throw "MEMORY_INVALID_RECORD $($rows.Count+1): $($_.Exception.Message)" }
    }
    if ($Append) {
        $allowed = @('id','project_id','key','kind','state','summary','mission_id','supersedes','reason','depends_on',
            'source_ref','review_ref','approval_ref','valid_until')
        foreach ($name in $Append.PSObject.Properties.Name) {
            if ($name -notin $allowed) { throw "MEMORY_UNEXPECTED_FIELD: $name" }
        }
        Assert-MemoryEntry $Append $File.ProjectId $byId $latest
        $rows.Add($Append)
        $byId[$Append.id]=$latest[$Append.key]=$Append
    }
    $issues=@{}
    foreach ($r in $rows) {
        $new = $Append -and $r.id -eq $Append.id
        if ($latest[$r.key].id -ne $r.id) { $issues[$r.id]="SUPERSEDED:$($latest[$r.key].id)"; continue }
        $hashes=[ordered]@{}
        foreach ($field in @('source_ref','review_ref','approval_ref')) {
            if (!$r.$field) { continue }
            try { $hash = Get-MemoryEvidenceHash $Project $r.$field $field $cache }
            catch {
                if ($new) { throw }
                $issues[$r.id]="EVIDENCE_UNAVAILABLE:$field"; break
            }
            if ($hashes.Values -contains $hash) { throw "MEMORY_DISTINCT_EVIDENCE_REQUIRED: $field" }
            $hashes[$field]=$hash
            if (!$new -and $hash -ne $r.hashes.$field) { $issues[$r.id]="EVIDENCE_CHANGED:$field"; break }
        }
        if ($new) {
            $r | Add-Member -NotePropertyName hashes -NotePropertyValue $hashes
            $r | Add-Member -NotePropertyName recorded_utc -NotePropertyValue ([datetime]::UtcNow.ToString('o'))
        }
        if ($issues.ContainsKey($r.id)) { continue }
        if ($r.state -notin @('VERIFIED','CONFIRMED')) { $issues[$r.id]=$r.state; continue }
        if ($r.valid_until -and [string]$r.valid_until -lt [datetime]::UtcNow.ToString('yyyy-MM-dd')) { $issues[$r.id]='EXPIRED'; continue }
        foreach ($dep in $r.depends_on) {
            if ($issues.ContainsKey($dep)) {
                if ($new) { throw "MEMORY_DEPENDENCY_INACTIVE: $dep" }
                $issues[$r.id]="DEPENDENCY:$dep"; break
            }
        }
    }
    [pscustomobject]@{Rows=$rows; ById=$byId; Latest=$latest; Issues=$issues; Indexed=[bool]$File}
}

function Get-MemoryAncestors($Memory,$Ids) {
    $linked=@{}
    foreach ($id in $Ids) { $linked[$id]=$true }
    # Only backward references are accepted, so one reverse pass suffices.
    for ($i=$Memory.Rows.Count-1; $i -ge 0; $i--) {
        $r=$Memory.Rows[$i]
        if ($linked.ContainsKey($r.id)) { foreach ($dep in $r.depends_on) { $linked[$dep]=$true } }
    }
    return $linked
}

function Get-MemoryImpact($Memory, $Events, $Proposed) {
    # Replay links, not historical authority. A subsequent, reviewed task can cover a
    # completed one. An unreviewed dispatch never clears a pending recheck.
    $tasks=@{}; $affected=@{}; $pending=@{}
    foreach ($e in $Events) {
        $id=[string]$e.task_id
        switch ($e.event) {
            'DISPATCH' {
                $tasks[$id]=$e
                $affected.Remove($id)
                $pending.Remove($id)
                $bad=@(foreach ($ref in $e.memory_refs) {
                    $item=$Memory.ById[[string]$ref]
                    if (!$item -or $Memory.Issues.ContainsKey($ref) -or ($item.mission_id -and $item.mission_id -ne $e.mission_id)) { $ref }
                })
                if ($bad.Count) { $affected[$id]=$bad }
            }
            'PASS' {
                $covered=$tasks[$id].rechecks_task_id
                if ($covered) { $affected.Remove($covered); $pending.Remove($covered) }
                if ($affected.ContainsKey($id)) { $pending[$id]=$e.mission_id }
            }
            'PARKED_TASK_CANCELLED' { $affected.Remove($id) }
        }
    }
    if ($Proposed) {
        $id=[string]$Proposed.task_id
        if ($Proposed.event -in @('DISPATCH','PASS') -and $affected.ContainsKey($id)) {
            throw "MEMORY_BASIS_INACTIVE: $id depends on $($affected[$id] -join ',')"
        }
        if ($Proposed.event -eq 'DISPATCH' -and $Proposed.rechecks_task_id) {
            $old=[string]$Proposed.rechecks_task_id
            if (!$Proposed.memory_refs -or !$pending.ContainsKey($old) -or $pending[$old] -ne $Proposed.mission_id) {
                throw 'MEMORY_RECHECK_TARGET_INVALID'
            }
            # A recheck must trace each affected input to a current version of
            # the same claim or its invalidated basis. A random good fact is insufficient.
            $updated = Get-MemoryAncestors $Memory $Proposed.memory_refs
            $keys = @{}
            foreach ($ref in $updated.Keys) { $keys[$Memory.ById[$ref].key]=$true }
            foreach ($bad in $affected[$old]) {
                $chain=Get-MemoryAncestors $Memory @($bad)
                $related=@($chain.Keys | Where-Object {
                    $Memory.Issues.ContainsKey($_) -and $keys.ContainsKey($Memory.ById[$_].key)
                })
                if (!$related.Count) { throw "MEMORY_RECHECK_UNRELATED: $old / $bad" }
            }
        }
        if ($Proposed.event -eq 'MISSION_COMPLETE' -and $pending.Values -contains $Proposed.mission_id) {
            throw 'MEMORY_RECHECK_REQUIRED: complete a separate reviewed correction for the affected task'
        }
    }
    [pscustomobject]@{Tasks=$tasks; Affected=$affected; Pending=$pending}
}
