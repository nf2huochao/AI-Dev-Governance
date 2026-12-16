# Two persistent local PowerShell workers. No AI, messaging or platform permission is simulated as proof.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$scripts=Join-Path $root 'scripts'
$p=(New-Item -ItemType Directory -Path (Join-Path $root ('.test-artifacts/rolling-'+[guid]::NewGuid().ToString('N')))).FullName
$log="$p/.ai-governance/RELAY_EVENTS.jsonl"
$writer="$scripts/add-relay-event.ps1"
$task='T1'
$script:num=0
$script:rejected=0
$ids=@{CORE_ARCHITECT='tc';MISSION_PLANNER='tp';BUILD_EXECUTOR='te'}
function Save($ref,$value) { [IO.File]::WriteAllText("$p/$ref",$value,[Text.UTF8Encoding]::new($false)) }
function Verify($ok,$msg) { if (!$ok) { throw $msg } }
function Reject([scriptblock]$action,$why) {
    $hash=(Get-FileHash $log).Hash
    try { & $action } catch {
        if ($_.Exception.Message -notmatch $why) { throw }
        Verify ($hash -eq (Get-FileHash $log).Hash) 'Rejected event changed history'
        $script:rejected++
        return
    }
    throw "Wrongly accepted $why"
}
function Snapshot { & "$scripts/check-relay.ps1" -ProjectPath $p -RollingStatus | ConvertFrom-Json }
function Record($obj) {
    $obj.schema_version=2
    $obj.project_id='local'
    $obj.task_id=$task
    $obj.mission_id='M1'
    $obj.execution_id="run-$task"
    if (!$obj.event_id) { $script:num++; $obj.event_id="e-$script:num" }
    if (!$obj.evidence_ref) { $obj.evidence_ref="$task.md" }
    Save 'event.json' ($obj|ConvertTo-Json -Depth 6)
    $script:written=@(& $writer -ProjectPath $p -EventPath "$p/event.json" -ExpectedLogHash (Get-FileHash $log).Hash)
}
function MainEvent($state) {
    $e=@{event=$state;status=$state;actor='mission-planner';thread_id='tp'}
    if ($state -in 'ACK','WORKING','HANDOFF') { $e.actor='build-executor';$e.thread_id='te' }
    if ($state -eq 'DISPATCH') { $e.contract_ref="$task.md";$e.target_thread_id=$e.target_handle='te' }
    if ($state -eq 'HANDOFF') { $e.handoff_ref="$task.md";$e.target_thread_id=$e.target_handle='tp' }
    if ($state -in 'REVIEW','PASS','REWORK') { $e.review_ref="$task.md" }
    Record $e
}
function LineEvent($op,$data=@{},$role='BUILD_EXECUTOR') {
    Record (@{event='WORK_LINE';action=$op;role_id=$role;thread_id=$ids[$role];evidence='local fixture'}+$data)
}
function Decide($op,$line,$attempt) {
    LineEvent $op @{line_id=$line;attempt_id=$attempt} 'MISSION_PLANNER'
}
function Reserve($line,$worker,$attempt,$grant='G1') {
    LineEvent RESERVE @{line_id=$line;worker_id=$worker;event_id=$attempt;grant_id=$grant;model='local';effort='high'}
}
function SendLine($line,$worker,$attempt) {
    LineEvent SENT @{line_id=$line;worker_id=$worker;attempt_id=$attempt}
}
function Deliver($line,$worker,$attempt,$file) {
    # Feed the actual persisted assignment to the same runspace on reuse.
    $evt=Get-Content $log -Tail 1 | ConvertFrom-Json
    Verify ($evt.action -eq 'SENT' -and $evt.line_id -eq $line -and $evt.attempt_id -eq $attempt) 'Expected a new assignment'
    $ps=$workers[$evt.worker_id]
    $ps.Commands.Clear()
    $null=$ps.AddScript({
        param($base,$event,$file)
        $global:sequence++
        [IO.File]::WriteAllText("$base/$file","$($event.worker_id) $($event.line_id) $($event.attempt_id) $global:sequence")
    }).AddArgument($p).AddArgument($evt).AddArgument($file)
    $null=$ps.Invoke()
    if ($ps.HadErrors) { throw $ps.Streams.Error[0] }
    Save "$attempt.txt" ([IO.File]::ReadAllText("$p/$file"))
    LineEvent DELIVER @{line_id=$line;worker_id=$worker;attempt_id=$attempt;files=@($file);evidence_ref="$attempt.txt"}
}
function FinishLine($line,$attempt) {
    Decide ACCEPT $line $attempt
    LineEvent MERGE @{line_id=$line;attempt_id=$attempt}
}
function QueueTask($json,$grant='G1') {
    Save "$task.md" "PROJECT_ID: local`nTASK_ID: $task`nParallel Grant: $grant`nWork Queue JSON: $json"
}
Save 'fixture-summary.md' "Approval Status: APPROVED`nLocal test only"
$null=& "$scripts/init-governance.ps1" -ProjectPath $p -ProjectId local -ApprovedSummaryPath "$p/fixture-summary.md"
$bootstrap=[IO.File]::ReadAllText("$root/examples/RELAY_EVENTS.bootstrap.example.jsonl").Replace('example-project','local')
$bootstrap=$bootstrap.Replace('thread-core-example','tc').Replace('thread-planner-example','tp').Replace('thread-executor-example','te')
Save '.ai-governance/RELAY_EVENTS.jsonl' ($bootstrap -replace 'REPLACE_WITH_REAL_PLATFORM_[A-Z_]+','local-fixture')

$map=[IO.File]::ReadAllText("$p/.ai-governance/ROLE-MAP.md")
foreach ($id in $ids.Keys) {
    $mode=if ($id -eq 'CORE_ARCHITECT') {'CURRENT_CONTEXT | REUSE_CURRENT'} else {'CREATED_THREAD | ENSURE'}
    $map=$map -replace "(?m)^\| $id \|.*$", "| $id | $id | $mode | $($ids[$id]) | $($ids[$id]) | BOUND |"
}
Save '.ai-governance/ROLE-MAP.md' ($map.Replace('BOOTSTRAP_STATE: `ACTIVE`','BOOTSTRAP_STATE: `COMPLETE`'))
function ResumeState { & "$scripts/get-onboarding-status.ps1" -ProjectPath $p -DiscoveryRoots "$p/empty" -AsJson | ConvertFrom-Json }
$queue='[{"id":"A","goal":"first","files":["one.txt"],"after":[]},{"id":"B","goal":"collides","files":["ONE.txt"],"after":["A"]},{"id":"C","goal":"independent","files":["three.txt"],"after":[]},{"id":"D","goal":"next","files":["four.txt"],"after":[]}]'
QueueTask $queue
Reject { MainEvent DISPATCH } 'LINE_GRANT_REQUIRED'
$g=@{project_id='other';project_path=$p;human_ref='fixture-only';scope='PROJECT';max_workers=2;model='local';effort='high'}
function Grant($id) {
    Save "$id.json" ($g|ConvertTo-Json)
    LineEvent GRANT @{event_id=$id;evidence_ref="$id.json"} CORE_ARCHITECT
}
Reject { Grant 'G1' } 'LINE_GRANT_INVALID'
$g.project_id='local'
$g.project_path="$p/other"
Reject { Grant 'G1' } 'LINE_GRANT_INVALID'
$g.project_path=$p
Grant 'G1'
$workers=@{w1=[PowerShell]::Create();w2=[PowerShell]::Create()}
try {
    foreach ($state in 'DISPATCH','ACK','WORKING') { MainEvent $state }
    Reject { LineEvent RESERVE @{line_id='A';worker_id='NEW';grant_id='G1';model='other';effort='high'} } 'LINE_NOT_DISPATCHABLE'
    Reserve A NEW a1
    Verify ((Snapshot).reconcile_send -contains 'A') 'Recovery must reconcile unknown sends'
    Reject { Reserve A NEW again } 'LINE_NOT_DISPATCHABLE'
    SendLine A w1 a1
    Deliver A w1 a1 one.txt
    Verify ($script:written[-1] -match 'ROLLING_NEXT_CANDIDATE:' -and $script:written[-1] -match '"line_id":"C"') 'Delivery did not trigger refill advice'
    $hash=(Get-FileHash $log).Hash
    $dup=& $writer -ProjectPath $p -EventPath "$p/event.json" -ExpectedLogHash $hash
    Verify ($dup -match 'ALREADY_RECORDED' -and $hash -eq (Get-FileHash $log).Hash) 'Duplicate delivery'
    $s=Snapshot
    Verify ($s.pending_review -contains 'A' -and $s.next.worker_id -eq 'w1' -and $s.next.line_id -eq 'C') 'Missed refill during review'
    $resume=ResumeState
    Verify ($resume.rolling_work.next.line_id -eq 'C' -and $resume.current_task -eq 'T1') "Recovery failed $($resume.stage) $($resume.diagnostic)"
    Save '.ai-governance/RELAY_STATE.md' '- Current Task: stale'
    $conflict=ResumeState
    Verify ($conflict.stage -eq 'RECONCILE_CURRENT_TASK' -and !$conflict.rolling_work.next) 'Recovery recommended stale work'
    Reject { Reserve C w1 stale } 'LINE_SNAPSHOT_CONFLICT'
    Save '.ai-governance/RELAY_STATE.md' '- Current Task: T1'
    Reject { Reserve C NEW c0 } 'LINE_NOT_DISPATCHABLE'
    Reserve C w1 c1
    SendLine C w1 c1
    Reject { LineEvent DELIVER @{line_id='C';worker_id='w1';attempt_id='c1';files=@('one.txt')} } 'LINE_SCOPE_EXCEEDED'
    Deliver C w1 c1 three.txt
    Verify ((Get-Content "$p/three.txt") -eq 'w1 C c1 2') 'No actual second execution'
    Reject { LineEvent ACCEPT @{line_id='A';attempt_id='a1'} } 'LINE_BINDING_INVALID'
    Decide RETURN A a1
    Reserve A w1 a2
    SendLine A w1 a2
    Deliver A w1 a2 one.txt
    Verify ((Get-Content "$p/one.txt") -eq 'w1 A a2 3') 'Repair did not reuse author'
    Reject { Decide ACCEPT A a1 } 'LINE_STALE_ATTEMPT'
    Reject { MainEvent HANDOFF } 'LINE_WORK_OUTSTANDING'
    FinishLine A a2
    Reject { Decide REOPEN A a2 } 'LINE_REWORK_REQUIRED'
    Verify ((Snapshot).next.line_id -eq 'B') 'Released dependency missed'
    Verify ((Snapshot).dependencies_cleared -contains 'B') 'Watchdog dependency not visible'
    Reserve B w1 b1
    SendLine B w1 b1
    Reserve D NEW d1
    SendLine D w2 d1
    Verify (!(Snapshot).next) 'No artificial work'
    Reject { Reserve C NEW overflow } 'LINE_NOT_DISPATCHABLE'
    Deliver D w2 d1 four.txt
    LineEvent BLOCK @{line_id='B';attempt_id='b1';worker_id='w1'}
    Decide UNBLOCK B b1
    Verify ((Snapshot).next.line_id -eq 'B') 'Unblock did not resume'
    Reserve B w1 b2
    SendLine B w1 b2
    Deliver B w1 b2 one.txt
    FinishLine B b2
    FinishLine C c1
    FinishLine D d1
    foreach ($state in 'HANDOFF','REVIEW','REWORK','WORKING') { MainEvent $state }
    Decide REOPEN D d1
    Verify ((Snapshot).next.worker_id -eq 'w2') 'Formal rework lost original author'
    Reserve D w2 d2
    SendLine D w2 d2
    Deliver D w2 d2 four.txt
    FinishLine D d2
    foreach ($state in 'HANDOFF','REVIEW','PASS') { MainEvent $state }
    $task='T2'
    Save '.ai-governance/RELAY_STATE.md' '- Current Task: T2'
    QueueTask '[{"id":"E","goal":"owner","files":["src/a.txt"],"after":[]},{"id":"F","goal":"collision","files":["SRC\\a.txt"],"after":[]},{"id":"G","goal":"independent","files":["g.txt"],"after":[]},{"id":"H","goal":"beyond capacity","files":["h.txt"],"after":[]}]'
    foreach ($state in 'DISPATCH','ACK','WORKING') { MainEvent $state }
    Verify ((Snapshot).next.worker_id -eq 'w1') 'Pool did not survive task change'
    Reserve E w1 e1
    Reject { Reserve F w2 f1 } 'LINE_NOT_DISPATCHABLE'
    Reserve G w2 slot-g1
    Reject { Reserve H NEW h1 } 'LINE_NOT_DISPATCHABLE'
    Verify (!(Snapshot).ready_to_refill) 'Exceeded worker cap with an unconfirmed send'
    LineEvent LOST @{line_id='G';attempt_id='slot-g1';worker_id='w2'}
    Verify ((Snapshot).next.worker_id -eq 'NEW') 'Replacement not offered after proven loss'
    Reserve G NEW slot-g2
    $workers['w3']=[PowerShell]::Create()
    SendLine G w3 slot-g2
    Deliver G w3 slot-g2 g.txt
    FinishLine G slot-g2
    LineEvent LOST @{line_id='E';attempt_id='e1';worker_id='w1'}
    Verify ((Snapshot).next.worker_id -eq 'w3') 'Remaining idle worker was skipped'
    LineEvent REVOKE @{} CORE_ARCHITECT
    Reject { Reserve E w3 e2 } 'LINE_NOT_DISPATCHABLE'
    LineEvent SERIAL @{} MISSION_PLANNER
    foreach ($state in 'HANDOFF','REVIEW','PASS') { MainEvent $state }
    LineEvent RETIRE @{worker_id='w3'}
    $task='T3'
    $g.scope='TASK';$g.task_id='T2'
    Grant 'G2'
    QueueTask $queue G2
    Reject { MainEvent DISPATCH } 'LINE_GRANT_REQUIRED'
    Write-Output "Rolling: actual local w1 A -> C -> A repair; $rejected rejected; no platform attestation."
} finally {
    foreach ($ps in $workers.Values) { $ps.Dispose() }
}
