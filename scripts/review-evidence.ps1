# Helpers for the opt-in review path in check-relay.ps1.
# Local evidence can disprove a claim. It cannot authenticate a reviewer or a user.
. (Join-Path $PSScriptRoot 'work-checks.ps1')
$workMethods=@('SOURCE_EXCERPT','COPY_RULES','SCALE_INTEGER')
function Read-QualityFile($Project,$Event,$Receipt,[string]$Key,$Ref) {
    if ($Ref -isnot [string]) { throw "QUALITY_REFERENCE_REQUIRED: $Key" }
    $path=Resolve-ProjectEvidence $Project $Ref $Key
    $hash=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    if ($null -ne $Receipt) {
        $Receipt[$Key]=$hash
    } elseif (!$Event.quality_hashes -or $Event.quality_hashes.$Key -ne $hash) {
        throw "QUALITY_EVIDENCE_CHANGED: $Key"
    }
    $text=[IO.File]::ReadAllText($path,[Text.Encoding]::UTF8)
    if ([string]::IsNullOrWhiteSpace($text)) { throw "QUALITY_EMPTY: $Key" }
    return $text
}

function Read-ReviewCriteria($Project,$Event,$Text,$Outcome,$Receipt) {
    if ($Text -notmatch '(?im)^[ \t]*(Review Mode|Criteria JSON)[ \t]*:') { return }
    if ((Get-RoleMapField $Text 'Review Mode') -ne 'PER_CRITERION' -or !$Outcome) { throw 'QUALITY_MODE_OR_OUTCOME_REQUIRED' }
    $ref=Get-OutcomeValue $Text 'Requirement Ref'
    $null=Read-QualityFile $Project $Event $Receipt requirement $ref
    $raw=Get-OutcomeValue $Text 'Criteria JSON'
    if ($raw -notmatch '^\[') { throw 'QUALITY_CRITERIA_ARRAY_REQUIRED' }
    $criteria=@{}
    foreach ($rule in ($raw | ConvertFrom-Json)) {
        if ($rule.id -isnot [string] -or $rule.id -notmatch '^[a-z0-9][a-z0-9_-]{0,47}$' -or
            $criteria.ContainsKey($rule.id) -or $rule.method -isnot [string] -or
            $rule.method -notin (@('EXACT_TEXT','REVIEW','USER')+$workMethods) -or $rule.expected -isnot [string] -or !$rule.expected.Trim()) {
            throw 'QUALITY_CRITERION_INVALID'
        }
        if ($rule.method -in $workMethods) { Read-WorkBasis $Project $rule $Event $Receipt }
        $criteria[$rule.id]=$rule
    }
    if (!$criteria.Count) { throw 'QUALITY_CRITERIA_REQUIRED' }
    if ($Outcome.Level -eq 'USER_ACCEPTED' -and 'USER' -notin @($criteria.Values | ForEach-Object { $_.method })) {
        throw 'QUALITY_USER_EVIDENCE_REQUIRED'
    }
    return $criteria
}

function Confirm-CriterionEvidence($Project,$Event,$Text,$Handoff,$HandoffText,$Outcome,$Criteria,$Receipt) {
    Confirm-OutcomeLinks $Outcome $HandoffText $Text
    $ref=Get-OutcomeValue $Text 'Core End-to-End Evidence'
    $raw=Read-QualityFile $Project $Event $Receipt manifest $ref
    if ($raw -notmatch '^\s*\{') { throw 'QUALITY_MANIFEST_REQUIRED' }
    $report=$raw | ConvertFrom-Json
    $context=[ordered]@{
        project_id=$Event.project_id;task_id=$Event.task_id;execution_id=$Event.execution_id
        outcome_id=$Outcome.Id;build_ref=(Get-OutcomeValue $HandoffText 'Build Ref')
        handoff_event_id=$Handoff.event_id;reviewer_thread_id=$Event.thread_id
    }
    foreach ($key in $context.Keys) {
        if ($report.$key -isnot [string] -or !$report.$key.Trim() -or $report.$key -cne $context[$key]) {
            throw "QUALITY_CONTEXT_MISMATCH: $key"
        }
    }
    if ($report.checks -isnot [array] -or $report.checks.Count -ne $Criteria.Count) { throw 'QUALITY_COVERAGE' }
    if ($null -ne $report.unresolved -and ($report.unresolved -isnot [array] -or $report.unresolved.Count)) {
        throw 'QUALITY_UNRESOLVED: report'
    }
    $seen=@{}
    $outputs=@{}
    foreach ($row in $report.checks) {
        $id=$row.id
        if ($id -isnot [string] -or $seen.ContainsKey($id) -or !$Criteria.ContainsKey($id) -or $Criteria[$id].id -cne $id) {
            throw 'QUALITY_COVERAGE'
        }
        $seen[$id]=$true
        $rule=$Criteria[$id]
        if ($row.verdict -isnot [string] -or $row.verdict -ne 'PASS' -or $row.counter_result -isnot [string] -or
            $row.counter_result -ne 'CLEAR' -or $row.counter_check -isnot [string] -or !$row.counter_check.Trim() -or
            $row.observation -isnot [string] -or !$row.observation.Trim()) { throw "QUALITY_UNRESOLVED: $id" }
        $actual=Read-QualityFile $Project $Event $Receipt "item_$id" $row.evidence_ref
        if ($rule.method -eq 'EXACT_TEXT') {
            $output=Resolve-ProjectEvidence $Project $row.evidence_ref 'exact output'
            if ($outputs.ContainsKey($output)) { throw "QUALITY_REUSED_OUTPUT: $id" }
            $outputs[$output]=$true
            if (![string]::Equals($actual,$rule.expected,[StringComparison]::Ordinal) -or
                ![string]::Equals($actual,$row.observation,[StringComparison]::Ordinal)) { throw "QUALITY_EXPECTED_MISMATCH: $id" }
        } else {
            if ($row.reason -isnot [string] -or !$row.reason.Trim()) { throw "QUALITY_REASON_REQUIRED: $id" }
            if ($rule.method -in $workMethods) {
                Test-WorkOutput $rule $actual
                if ($rule.method -eq 'SCALE_INTEGER' -and !$actual.Equals($row.observation)) { throw 'WORK_OBSERVATION_MISMATCH' }
            }
            if ($rule.method -eq 'USER') {
                if ($row.feedback_ref -isnot [string] -or !$row.feedback_ref.Trim()) { throw "QUALITY_USER_EVIDENCE_REQUIRED: $id" }
                $null=Read-QualityFile $Project $Event $Receipt "feedback_$id" $row.feedback_ref
            }
        }
    }
}
