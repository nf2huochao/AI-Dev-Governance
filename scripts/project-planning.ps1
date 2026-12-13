# Local routing advice only. The host interprets the conversation, checks native
# evidence and locates actual approval. No interview state is saved by this module.
function Test-StartupSummaryMarker([string]$Text) {
    # A planning prompt can contain examples of both statuses. Accept one
    # unambiguous status outside example blocks, including the legacy Chinese form.
    $marker=$null
    $fence=''
    foreach ($line in ($Text -split '\r?\n')) {
        if ($fence) {
            if ($line.Trim() -eq $fence) { $fence='' }
            continue
        }
        if ($line -match '^\s*(`{3,}|~{3,})') { $fence=$Matches[1]; continue }
        if ($line -match '^\s*Document Type\s*[:：]\s*PLANNING_PROMPT\s*$') { return $false }
        if ($line -match '^\s*(?:Approval Status|用户审查与批准状态)\s*[:：]\s*(.*?)\s*$') {
            if ($null -ne $marker) { return $false }
            $marker=$Matches[1]
        }
    }
    return $marker -eq 'APPROVED'
}

function Get-PlanningAdvice($State,$Role,$Intent,$Gaps,[bool]$Assessed) {
    $promptOnly=$State.stage -eq 'PROMPT_ONLY'
    $advice=[ordered]@{
        action='KEEP_STAGE'; authority_granted=$false; requires_native_verification=(!$promptOnly)
        focus=$null; question=$null; open_items=@()
    }
    $change=$false
    if (!$promptOnly) {
        if ($Role -ne 'CORE_ARCHITECT' -or $State.structure -ne 'VALID') { return $advice }
        if ($State.stage -in @('VERIFY_STARTUP','RESUME_PROJECT','RESUME_RELAY','REVIEW_MISSION')) {
            if ($Intent -ne 'Revise') { $advice.action='REUSE_SUMMARY'; return $advice }
            $change=$true
        } elseif ($State.stage -notin @('HUMAN_REVIEW_REQUIRED','APPROVE_SUMMARY') -or $State.last_logged_task) {
            return $advice
        }
    }

    # The conversation supplies only unresolved, material gaps in priority order.
    # On revision pass only gaps caused by the change, never a new questionnaire.
    $questions=@{
        Goal='这次最想解决的实际问题是什么？'
        Audience='这份成果主要给谁用？'
        Scope='最重要的是让使用者完成哪一件事？'
        Acceptance='看到什么实际结果，你会认为做到了？'
        Quality='能举一个你认为做得好的例子吗？'
        Materials='有哪些现成材料可以复用？'
        Evidence='什么证据能说明成果真的能用？'
        Constraint='这次最重要的一条限制是什么？'
        Budget='这次的投入上限是多少？'
        Risk='哪项不确定的前提最可能改变你的决定？'
    }
    $remaining=@(foreach ($gap in $Gaps) {
        if (!$questions.ContainsKey($gap)) { throw "UNKNOWN_PLANNING_GAP: $gap" }
        $gap
    })
    $remaining=@($remaining | Select-Object -Unique)
    $advice.open_items=$remaining
    if ($change) {
        $advice.action='REVIEW_CHANGE'
        if ($remaining.Count) {
            $advice.focus=$remaining[0]
            $advice.question=$questions[$advice.focus]
        }
        return $advice
    }
    if ($Intent -in @('Draft','PromptOnly')) {
        $advice.action=if ($promptOnly) { 'PROMPT_ONLY' } else { 'DRAFT_SUMMARY' }
        return $advice
    }
    if ($State.stage -eq 'APPROVE_SUMMARY' -and $Intent -eq 'Discuss' -and !$Assessed) {
        $advice.action='REVIEW_DRAFT'; return $advice
    }
    if (!$Assessed) { $advice.action='ASSESS_GAPS'; return $advice }
    if ($remaining.Count -and $Intent -in @('Skip','Decide')) {
        if ($Intent -eq 'Skip') { $advice.deferred=$remaining[0] }
        else { $advice.proposal_only=$remaining[0] }
        $remaining=@($remaining | Select-Object -Skip 1)
    }
    if ($remaining.Count) {
        $advice.action='ASK_ONE'
        $advice.focus=$remaining[0]
        $advice.question=$questions[$advice.focus]
    } elseif ($promptOnly) {
        $advice.action='CONFIRM_PROMPT'
        $advice.question='按这份理解生成最终提示词吗？'
    } else { $advice.action='DRAFT_SUMMARY' }
    return $advice
}
