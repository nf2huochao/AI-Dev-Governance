[CmdletBinding()]
param([string]$ProjectPath, [switch]$AsJson, [string[]]$DiscoveryRoots = @(), [switch]$PromptOnly,
    [ValidateSet('CORE_ARCHITECT','MISSION_PLANNER','BUILD_EXECUTOR','EXTERNAL_ADVISOR')][string]$Role='CORE_ARCHITECT',
    [string]$MemoryId,
    [ValidateRange(1,32)][int]$ContextLimit=8,
    [ValidateSet('Discuss','Skip','Decide','Draft','PromptOnly','Revise')][string]$PlanningIntent='Discuss',
    [AllowEmptyCollection()][string[]]$PlanningGaps)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'project-planning.ps1')
# Prompt authoring has no workspace, project discovery, team or permission side effects.
if ($PromptOnly -or $PlanningIntent -eq 'PromptOnly') {
    $result=[ordered]@{stage='PROMPT_ONLY';structure='NOT_CHECKED';may_start_mission=$false}
    $plan=Get-PlanningAdvice $result $Role $PlanningIntent $PlanningGaps ($PSBoundParameters.ContainsKey('PlanningGaps'))
    $result.planning=$plan
    $result.next_action=switch ($plan.action) {
        'PROMPT_ONLY' { '按现有信息交付独立提示词，注明假设和待定项，交付即停。' }
        'CONFIRM_PROMPT' { "概括已知要求。$($plan.question)" }
        'ASK_ONE' { $plan.question }
        default { '先从已有材料识别缺口，按影响选一个问题。' }
    }
    if ($AsJson) { $result | ConvertTo-Json -Depth 5 } else { Write-Output $result.next_action }
    return
}
if ([string]::IsNullOrWhiteSpace($ProjectPath)) { throw 'PROJECT_PATH_REQUIRED' }
. (Join-Path $PSScriptRoot 'role-map-parser.ps1')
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
$registry=$null; $events=@()
$result = [ordered]@{stage='CONFIRM_WORKSPACE'; structure='NOT_CHECKED'; may_start_mission=$false; next_action='请确认要使用的独立项目文件夹。'; diagnostic=$null}
try {
    if (-not (Test-Path -LiteralPath $ProjectPath -PathType Container)) {
        $result.stage='WORKSPACE_MISSING'; $result.next_action='项目目录不存在。请确认位置，由 Codex 在获得确认后创建。'
    } else {
        $project=(Resolve-Path -LiteralPath $ProjectPath).Path.TrimEnd('\','/')
        $g=Join-Path $project '.ai-governance'; $map=Join-Path $g 'ROLE-MAP.md'
        if (Test-Path -LiteralPath $g -PathType Container) {
            $result.stage='REPAIR_RECORDS'; $result.next_action='治理记录不完整，请让 Codex 检查并恢复已有记录，不要重新创建团队。'
            $registry=Read-RoleMap $map
            $mapText=[IO.File]::ReadAllText($map,[Text.Encoding]::UTF8)
            $override=Get-RoleMapField $mapText 'PROJECT_OVERRIDE'
            $transport=Get-RoleMapField $mapText 'EXTERNAL_REVIEW_TRANSPORT'
            $result['recorded_project_override']=$override
            $result['recorded_review_transport']=$transport
            $result['policy'] = & (Join-Path $PSScriptRoot 'check-policy-version.ps1') -ProjectPath $project -AsJson | ConvertFrom-Json
            $result['recorded_bootstrap_state']=$registry.BootstrapState
            if (-not $registry.ProjectPath -or [IO.Path]::GetFullPath($registry.ProjectPath).TrimEnd('\','/') -ne $project) { throw 'WORKSPACE_IDENTITY_CONFLICT' }
            $core=@($registry.Rows | Where-Object RoleId -eq 'CORE_ARCHITECT')
            if ($core.Count -ne 1) { throw 'CORE_BINDING_MISSING' }
            if ($core[0].BindingStatus -ne 'BOUND') {
                $result.stage='BIND_CURRENT_CONTEXT'; $result.next_action='请回到最初的 Codex 天枢核对话，由它核实自身通信身份；不要新建替代天枢核。'
            } else {
                $team=@($registry.Rows | Where-Object RoleId -in @('MISSION_PLANNER','BUILD_EXECUTOR'))
                if ($team.Count -ne 2) { throw 'TEAM_RECORDS_MISSING' }
                if (@($team | Where-Object BindingStatus -ne 'BOUND').Count) {
                    $result.stage='CREATE_TEAM'; $result.next_action='由 Codex 核实两个角色的现有创建结果，只建立确实缺失的角色。'
                } else {
                    $null=& (Join-Path $PSScriptRoot 'check-role-bindings.ps1') -RoleMapPath $map
                    $result.stage='VERIFY_COMMUNICATION'; $result.next_action='由 Codex 核实真实收发与回唤记录；发送成功不等于通信测试成功。'
                    $eventsPath=Join-Path $g 'RELAY_EVENTS.jsonl'
                    $events=@(Get-Content -LiteralPath $eventsPath -Encoding UTF8 | Where-Object { $_.Trim() } | ForEach-Object { $_ | ConvertFrom-Json })
                    $contract=[IO.File]::ReadAllText((Join-Path $PSScriptRoot '../protocols/relay-contract.json')) | ConvertFrom-Json
                    $formal=@($events | Where-Object { $_.event -notin $contract.control_events })
                    $result['log_record_count']=$events.Count
                    $result['last_logged_task']=if($formal.Count){$formal[-1].task_id}else{$null}
                    $result['task_snapshots']=@(foreach($file in @('CURRENT_TASK.md','RELAY_STATE.md')) { Read-TaskSnapshot (Join-Path $g $file) })
                    # RECOVERY_ACK is also used by older business tasks. A task-bound
                    # acknowledgement cannot replace the team's HELLO/ACK execution.
                    # Still select incomplete team recoveries: never fall back to an
                    # older successful handshake when the new team recovery is open.
                    $latest=@($events | Where-Object {
                        $_.event -in @('BOOTSTRAP_HELLO','BOOTSTRAP_ACK') -or
                        ($_.event -in @('RECOVERY_HELLO','RECOVERY_ACK') -and [string]::IsNullOrWhiteSpace([string]$_.task_id))
                    })
                    if ($latest.Count) {
                        $last=$latest[-1]; $mode=if($last.event -like 'RECOVERY_*'){'Recovery'}else{'Initial'}
                        $null=& (Join-Path $PSScriptRoot 'check-bootstrap.ps1') -EventsPath $eventsPath -RoleMapPath $map -ExecutionId $last.execution_id -Mode $mode
                        # Local records can suggest the next review, but cannot authenticate communication.
                        $result.stage='HUMAN_REVIEW_REQUIRED'
                        $result.next_action='本地通信记录格式完整，仍需核对原始平台记录。核实真实通信后按需澄清目标并起草摘要（外参师跨工具审查/MCP 为可选增强，不阻断启动）；文件不能自动放行开发。'
                        $summary=Join-Path $g 'PROJECT-STARTUP-SUMMARY.md'
                        $result['summary_saved']=(Test-Path -LiteralPath $summary -PathType Leaf)
                        $approved=$false
                        if ($result.summary_saved) {
                            $text=[IO.File]::ReadAllText($summary, [Text.Encoding]::UTF8)
                            $approved=Test-StartupSummaryMarker $text
                            $result.stage='APPROVE_SUMMARY'
                            $result.next_action='已有项目摘要，请核对是否已在真实对话中批准；已有批准则复用，不重新规划。'
                            if ($approved) {
                                $result.stage='VERIFY_STARTUP'
                                $result.next_action='已保存标为获批的摘要。核实原始摘要批准、开工授权、通信及其余启动条件后才可发布首个 Mission（外参师跨工具审查/MCP 为可选，不阻断启动）；不要重新要求规划或复制同一摘要。'
                            }
                        }
                        $recordedException=($transport -eq 'MANUAL_COPY' -and -not [string]::IsNullOrWhiteSpace($override))
                        if ($registry.BootstrapState -eq 'COMPLETE' -or ($approved -and ($formal.Count -gt 0 -or $recordedException))) {
                            $result.stage='REPAIR_RECORDS'
                            if (-not $approved) { throw 'COMPLETED_STARTUP_SUMMARY_MISSING_OR_UNAPPROVED' }
                            foreach ($file in @('PROJECT-INDEX.md','DEVELOPMENT-RULES.md','CURRENT_MISSION.md','RELAY_STATE.md')) {
                                $path=Join-Path $g $file
                                if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or [string]::IsNullOrWhiteSpace([IO.File]::ReadAllText($path))) { throw "COMPLETED_STARTUP_RECORD_MISSING: $file" }
                            }
                            $result.stage='RESUME_PROJECT'
                            $result.next_action='项目记录显示初始化已完成。核对已有真实授权与当前 Mission 后继续，不重建团队或重复规划；本地 COMPLETE 不证明平台核验通过。'
                            if ($formal.Count) {
                                $current=$formal[-1]
                                $result.stage='RESUME_RELAY'
                                $result['current_mission']=$current.mission_id
                                $result['current_task']=$current.task_id
                                $result['relay_status']=$current.status
                                $result['context_authentication']='UNVERIFIED_LOCAL_RECORDS'
                                $result.next_action="项目已有接力记录：$($current.task_id) / $($current.status)。由对应角色读取任务、交接与真实对话证据，从当前步骤恢复；不重走初始化、不自动重发任务。"
                                $finished=@($events | Where-Object { $_.event -eq 'MISSION_COMPLETE' -and $_.mission_id -eq $current.mission_id })
                                if ($finished.Count) {
                                    $result.stage='REVIEW_MISSION'
                                    $result['next_owner']='CORE_ARCHITECT'
                                    $result.next_action='已有 Mission 完成报告，请天枢核核对目标与 Gate 证据；不要为了继续而创建无价值 TASK。日志不能自行通过 Gate。'
                                }
                            }
                            if($registry.BootstrapState -ne 'COMPLETE'){
                                $result.stage='RECONCILE_ACTIVE_PROJECT'
                                $result['next_owner']='CORE_ARCHITECT'
                                $result.next_action='已有开发接力但启动记录仍为 ACTIVE。核对当前任务与已有真实批准，修复状态不一致；不要重建团队、重新规划或自动重发任务。'
                            }
                            if($recordedException){
                                $result.stage='REVIEW_PROJECT_EXCEPTION'
                                $result['next_owner']='CORE_ARCHITECT'
                                $result['mcp_verification']='NOT_ESTABLISHED_BY_MANUAL_REVIEW'
                                $result.next_action='已有人工外审替代记录和开发上下文。由天枢核定位原始人类批准、适用范围及外参师材料，再决定如何接续当前任务；不重走初始化、不把人工外审当 MCP 通过，文件不能自行授权。'
                            }
                            try{
                                $null=& (Join-Path $PSScriptRoot 'check-relay.ps1') -ProjectPath $project
                            }catch{
                                $result.stage='REPAIR_RELAY';$result.structure='INVALID'
                                $result['next_owner']='MISSION_PLANNER'
                                $result.diagnostic=$_.Exception.Message
                                $result.next_action='现有接力日志未通过结构检查。保留当前任务、原始历史和真实执行证据，由司策令定位首个错误并提出显式修复方案；不要删日志、补造历史、重建团队或把问题改成重新初始化。'
                            }
                        }
                        if($result.structure -ne 'INVALID'){$result.structure='VALID'}
                    }
                }
            }
        }
    }
} catch {
    $result.structure='INVALID'
    $result.diagnostic=$_.Exception.Message
    if ($result.stage -ne 'VERIFY_COMMUNICATION') {
        $result.stage='REPAIR_RECORDS'; $result.next_action='请让 Codex 核查缺失资料、身份或工作区冲突，恢复并保留原记录，不要重新创建团队。'
    }
}
# Keep both sources visible. No file timestamp or task-number ordering can decide
# which record is true, and a mismatch must not silently dispatch an old task.
if ($result.Contains('task_snapshots')) {
    $snapshotIds=@($result.task_snapshots | ForEach-Object { $_.task_ids } | Select-Object -Unique)
    $logged=[string]$result.last_logged_task
    $mismatch=($snapshotIds.Count -gt 1) -or ($snapshotIds.Count -gt 0 -and (-not $logged -or $snapshotIds[0] -ne $logged))
    $result['task_consistency']=if($mismatch){'MISMATCH'}elseif($snapshotIds.Count){'MATCH_UNVERIFIED'}else{'SNAPSHOT_TASK_UNAVAILABLE'}
    if($mismatch){
        $result['current_task']=$null
        $result['current_mission']=$null
        $result['relay_status']=$null
        $result['reconciliation_required']=$true
        $result['context_authentication']='UNVERIFIED_CONFLICTING_RECORDS'
        # Preserve a genuine communication/identity blocker as the primary stage.
        if($result.stage -in @('RESUME_PROJECT','RESUME_RELAY','REVIEW_MISSION','RECONCILE_ACTIVE_PROJECT','REVIEW_PROJECT_EXCEPTION','REPAIR_RELAY')){
            $result.stage='RECONCILE_CURRENT_TASK'
            $result['next_owner']='CORE_ARCHITECT'
            $result.next_action='事件日志与当前任务快照不一致。核对最新原生交接、用户批准和责任人，保留历史并记录恢复检查点；不要按旧任务重发，也不要编造缺失事件。原有日志错误仍须处理。'
        }
    }
}
# The projection cannot resolve a conflicting snapshot, grant approval or mask a relay error.
if ($registry -and $result.structure -ne 'INVALID') {
    try {
        . (Join-Path $PSScriptRoot 'project-context.ps1')
        $result['memory']=Get-ProjectContext $project $events $result $Role $ContextLimit $MemoryId
        $m=$result.memory
        if ($result.stage -in @('RESUME_RELAY','RESUME_PROJECT','REVIEW_MISSION')) {
            if ($m.status -eq 'MISSION_CONFLICT') {
                $result.stage='RECONCILE_CURRENT_TASK'
                $result['current_task']=$null
                $result['current_mission']=$null
                $result['relay_status']=$null
                $result['reconciliation_required']=$true
                $result['next_owner']='CORE_ARCHITECT'
                $result.next_action='当前 Mission 与交接记录不一致。先核实原始批准和交接，再恢复工作。'
            } elseif ($result.stage -eq 'REVIEW_MISSION' -and $m.mission_recheck_required) {
                $result.stage='RECHECK_PROJECT_MEMORY'
                $result['next_owner']='CORE_ARCHITECT'
                $result.next_action='已结项任务的依据发生变化。由天枢核评估影响及是否需批准新 Mission，保留历史，不重开旧任务。'
            } elseif ($m.affected_tasks -contains $result.current_task) {
                $result.stage='RECHECK_PROJECT_MEMORY'
                $result['next_owner']='MISSION_PLANNER'
                $result.next_action='当前任务或结项依据已失效。先核对原始证据和受影响结论，保留历史，无依赖工作可继续。'
            } elseif ($m.mission_recheck_required) {
                $result.next_action+=' 本阶段还有受影响的已验收任务，结项前需要独立复核。'
            }
        }
    } catch {
        $result.structure='INVALID'
        $result.diagnostic=$_.Exception.Message
        if ($result.stage -in @('RESUME_RELAY','RESUME_PROJECT','REVIEW_MISSION','VERIFY_STARTUP','HUMAN_REVIEW_REQUIRED')) {
            $result.stage='REPAIR_RECORDS'
            $result.next_action='项目记忆索引缺失或损坏。保留原记录，从原始资料核对恢复，不重建空历史。'
        }
    }
}
# Run after reconciliation: a planning request never overrides recovery or an existing approval.
$result['planning']=Get-PlanningAdvice $result $Role $PlanningIntent $PlanningGaps ($PSBoundParameters.ContainsKey('PlanningGaps'))
if ($result.planning.action -eq 'REVIEW_CHANGE') {
    $result.next_action='保留已有批准和接力进度，只核对变更影响及所需决定。' + $result.planning.question
}
# A package release does not update an installed Skill or a project's role copies.
try {
    $inspection=@{InspectOnly=$true}
    if($DiscoveryRoots.Count){
        $inspection.DiscoveryRoots=$DiscoveryRoots
        $inspection.TargetPath=Join-Path $DiscoveryRoots[0] 'AIDG'
    }
    $result['installation']=& (Join-Path $PSScriptRoot 'install-local-skill.ps1') @inspection | ConvertFrom-Json
    if($result.installation.conflict){$result.next_action+=' 检测到同名 Skill 安装，请核对本轮实际加载路径；不自动覆盖或迁移现役项目。'}
}catch{
    $result['installation_diagnostic']=$_.Exception.Message
}
if ($result.Contains('policy') -and $result.policy.status -ne 'MATCH') {
    $result.next_action += ' 请在任务边界核对规则版本差异，保留已有角色与历史；不要直接覆盖。'
}
if ($AsJson) { $result | ConvertTo-Json -Depth 10 } else {
    Write-Output $result.next_action
    Write-Output "Stage: $($result.stage); local state only; may_start_mission=false"
    if ($result.diagnostic) { Write-Output "Diagnostic: $($result.diagnostic)" }
}
