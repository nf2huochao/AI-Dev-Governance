[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ProjectPath,[Parameter(Mandatory=$true)][string]$RulesRef)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'project-evidence.ps1')
. (Join-Path $PSScriptRoot 'review-evidence.ps1')
$project=(Resolve-Path -LiteralPath $ProjectPath).Path
$hashes=@{}
$raw=Read-QualityFile $project $null $hashes rules $RulesRef
if ($raw -notmatch '^\s*\[') { throw 'WORK_LIST_REQUIRED' }
$ids=@{}
foreach ($rule in ($raw | ConvertFrom-Json)) {
    if ($rule.id -isnot [string] -or $rule.id -notmatch '^[a-z0-9][a-z0-9_-]{0,47}$' -or $ids.ContainsKey($rule.id) -or
        $rule.method -isnot [string] -or $rule.method -notin $workMethods -or
        $rule.expected -isnot [string] -or !$rule.expected.Trim()) { throw 'WORK_RULE_INVALID' }
    $ids[$rule.id]=$true
    Read-WorkBasis $project $rule $null $hashes
    $output=Read-QualityFile $project $null $hashes "item_$($rule.id)" $rule.evidence_ref
    Test-WorkOutput $rule $output
}
if (!$ids.Count) { throw 'WORK_LIST_REQUIRED' }
[ordered]@{stage='DRAFT_CHECKED';checked=$ids.Count;independent_review=$false;user_accepted=$false;may_publish=$false;sha256=$hashes} | ConvertTo-Json
