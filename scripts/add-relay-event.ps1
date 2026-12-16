[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ProjectPath,
    [Parameter(Mandatory=$true)][string]$EventPath,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedLogHash,
    [switch]$CheckOnly
)
$ErrorActionPreference='Stop'
$project=(Resolve-Path -LiteralPath $ProjectPath).Path.TrimEnd('\','/')
$log=Join-Path $project '.ai-governance/RELAY_EVENTS.jsonl'
if (-not (Test-Path -LiteralPath $log -PathType Leaf)) { throw 'RELAY_HISTORY_RECOVERY_REQUIRED' }
$item=Get-Item -LiteralPath $log
while($item.FullName -ne $project){
    if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'RELAY_LOG_LINK_FORBIDDEN'}
    $item=Get-Item -LiteralPath (Split-Path -Parent $item.FullName)
}
$raw=[IO.File]::ReadAllText((Resolve-Path -LiteralPath $EventPath),[Text.Encoding]::UTF8)
if($raw -notmatch '^\s*\{'){throw 'EVENT_OBJECT_REQUIRED'}
$event=$raw|ConvertFrom-Json
if($null -eq $event -or $event -isnot [pscustomobject]){throw 'EVENT_OBJECT_REQUIRED'}
if([string]::IsNullOrWhiteSpace([string]$event.event_id)){throw 'LOCAL_EVENT_ID_REQUIRED: not a platform message ID'}
if([string]$event.schema_version -ne '2'){throw 'NEW_EVENT_SCHEMA_2_REQUIRED'}
# Stable property ordering makes harmless input formatting/order changes idempotent.
function Stable($value){
    if($null -eq $value){return 'null'}
    if($value -is [string] -or $value -is [ValueType]){return (ConvertTo-Json -InputObject $value -Compress -Depth 32)}
    if($value -is [array]){return ('['+(@($value|ForEach-Object{Stable $_}) -join ',')+']')}
    $pairs=@(foreach($p in @($value.PSObject.Properties|Sort-Object Name)){(ConvertTo-Json -InputObject $p.Name -Compress)+':'+(Stable $p.Value)})
    '{'+($pairs -join ',')+'}'
}
# These fields are derived locally. Never import an asserted fingerprint or coverage.
$derived=@('artifact_sha256','result_sha256','covered_memory_ids','quality_hashes','line_sha256')
foreach ($name in $derived) {
    if ($event.PSObject.Properties.Name -contains $name) { throw "RELAY_RESERVED_FIELD: $name" }
}
$serialized=$event|ConvertTo-Json -Compress -Depth 32
$stream=$null;$appending=$false;$originalLength=0
try{
    # Single writer including non-cooperating appenders; no polling for a lock.
    $access=if ($CheckOnly) { [IO.FileAccess]::Read } else { [IO.FileAccess]::ReadWrite }
    $stream=[IO.File]::Open($log,[IO.FileMode]::Open,$access,[IO.FileShare]::Read)
    $originalLength=$stream.Length
    $memory=New-Object IO.MemoryStream
    try{$stream.CopyTo($memory);$bytes=$memory.ToArray()}finally{$memory.Dispose()}
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$actualHash=([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-','')}finally{$sha.Dispose()}
    $text=[Text.Encoding]::UTF8.GetString($bytes).TrimStart([char]0xFEFF)
    $lines=@($text -split '\r?\n'|Where-Object{-not [string]::IsNullOrWhiteSpace($_)})
    $records=@($lines|ForEach-Object{$_|ConvertFrom-Json})
    $duplicates=@($records|Where-Object{[string]$_.event_id -eq [string]$event.event_id})
    if($duplicates.Count){
        foreach ($name in $derived) { $duplicates[0].PSObject.Properties.Remove($name) }
        if($duplicates.Count -ne 1 -or (Stable $duplicates[0]) -cne (Stable $event)){throw 'EVENT_ID_CONFLICT'}
        $null=& (Join-Path $PSScriptRoot 'check-relay.ps1') -ProjectPath $project -EventLines $lines
        Write-Output 'ALREADY_RECORDED: identical local event; no history change; platform_attestation=false'
        return
    }
    if($actualHash -ne $ExpectedLogHash){throw 'RELAY_LOG_CHANGED: re-read once at the next legitimate event; do not blindly retry'}
    $prospective=@($lines)+@($serialized)
    $quality=@{}
    $advice=@{}
    $null=& (Join-Path $PSScriptRoot 'check-relay.ps1') -ProjectPath $project -EventLines $prospective -QualityReceipt $quality -WorkAdvice $advice
    if ($event.event -eq 'WORK_LINE') {
        $event | Add-Member line_sha256 $quality.line_sha256
    } elseif ($quality.Count) { $event | Add-Member quality_hashes $quality }
    # Do not reinterpret a historical PASS. Check evidence currency on new actions only.
    $reserve=($event.event -eq 'WORK_LINE' -and $event.action -eq 'RESERVE')
    if ($reserve -or $event.event -in @('DISPATCH','PASS','MISSION_COMPLETE')) {
        . (Join-Path $PSScriptRoot 'project-context.ps1')
        if ($reserve -or $event.event -eq 'DISPATCH') {
            $mission=Read-CurrentFields (Join-Path $project '.ai-governance/CURRENT_MISSION.md') @('Mission ID','User Outcome')
            if ($mission.mission_id -and $mission.mission_id -ne $event.mission_id) { throw 'CURRENT_MISSION_MISMATCH' }
            if (!$reserve -and $mission.user_outcome -and !$event.outcome_id) { throw 'MISSION_OUTCOME_REQUIRED: include outcome_id and required_delivery_level' }
        }
        $index=Read-ProjectMemory -Project $project
        $impact=Get-MemoryImpact $index ($records + @($event)) $event
        if ($reserve) {
            if ($impact.Affected.ContainsKey($event.task_id)) { throw 'MEMORY_BASIS_INACTIVE: work line' }
            foreach ($name in 'CURRENT_TASK.md','RELAY_STATE.md') {
                $snap=Read-TaskSnapshot (Join-Path $project ".ai-governance/$name")
                if ($snap -and @($snap.task_ids | Where-Object { $_ -ne $event.task_id }).Count) { throw 'LINE_SNAPSHOT_CONFLICT' }
            }
        }
        if ($impact.Coverage.Count) { $event | Add-Member covered_memory_ids $impact.Coverage }
    }
    $artifact=@{DISPATCH='contract_ref'; HANDOFF='handoff_ref'; REVIEW='review_ref'; PASS='review_ref'}[[string]$event.event]
    if ($artifact) {
        . (Join-Path $PSScriptRoot 'project-evidence.ps1')
        . (Join-Path $PSScriptRoot 'role-map-parser.ps1')
        $path=Resolve-ProjectEvidence $project $event.$artifact $artifact
        $event | Add-Member artifact_sha256 (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        if ($event.event -eq 'PASS') {
            $ref=Get-RoleMapField ([IO.File]::ReadAllText($path)) 'Core End-to-End Evidence'
            if ($ref) {
                $resultPath=Resolve-ProjectEvidence $project $ref 'Core End-to-End Evidence'
                $event | Add-Member result_sha256 (Get-FileHash -LiteralPath $resultPath -Algorithm SHA256).Hash
            }
        }
    }
    $serialized=$event|ConvertTo-Json -Compress -Depth 32
    if ($CheckOnly) {
        Write-Output 'RELAY_PREVIEW_ONLY: no message sent, no event appended, no authority granted'
        return
    }
    $separator=if($originalLength -gt 0 -and $bytes[-1] -ne 10){"`n"}else{''}
    $addition=[Text.UTF8Encoding]::new($false).GetBytes($separator+$serialized+"`n")
    $stream.Position=$originalLength;$appending=$true
    $stream.Write($addition,0,$addition.Length);$stream.Flush($true);$appending=$false
    Write-Output 'RELAY_EVENT_APPENDED: locally validated; original prefix preserved; platform_attestation=false'
    if ($advice.next -and $event.event -in 'WORKING','WORK_LINE') {
        Write-Output ('ROLLING_NEXT_CANDIDATE: '+($advice.next | ConvertTo-Json -Compress -Depth 5))
    }
}catch{
    if($stream -and $appending){
        try{$stream.SetLength($originalLength);$stream.Flush($true)}catch{throw 'APPEND_FAILED_RECOVERY_REQUIRED: do not retry or claim a complete event'}
    }
    throw
}finally{if($stream){$stream.Dispose()}}
