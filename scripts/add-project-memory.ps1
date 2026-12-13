[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ProjectPath,
    [Parameter(Mandatory=$true)][string]$EntryPath
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'project-memory.ps1')
$project = (Resolve-Path -LiteralPath $ProjectPath).Path.TrimEnd('\','/')
$file = Get-MemoryFile $project
if (!$file) { throw 'MEMORY_LEGACY_UNINDEXED: explicit adoption required' }
$raw = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $EntryPath),[Text.Encoding]::UTF8)
if ($raw -notmatch '^\s*\{') { throw 'MEMORY_OBJECT_REQUIRED' }
$entry = $raw | ConvertFrom-Json
# Reject stale replacements under the same write lock. Do not retry or rewrite old rows.
$stream = [IO.File]::Open($file.Path,'Open','ReadWrite','Read')
$length = $stream.Length
try {
    $reader = [IO.StreamReader]::new($stream,[Text.Encoding]::UTF8,$true,4096,$true)
    try { $text=$reader.ReadToEnd() } finally { $reader.Dispose() }
    $null = Read-ProjectMemory -Project $project -File $file -Lines ($text -split '\r?\n') -Append $entry
    $separator = if ($text -and !$text.EndsWith("`n")) { "`n" } else { '' }
    $bytes = [Text.Encoding]::UTF8.GetBytes($separator + ($entry | ConvertTo-Json -Depth 8 -Compress) + "`n")
    try {
        $stream.Position = $length
        $stream.Write($bytes,0,$bytes.Length)
        $stream.Flush($true)
    } catch { $stream.SetLength($length); throw }
} finally { $stream.Dispose() }
Write-Output "PROJECT_MEMORY_APPENDED: $($entry.id) local reference only; authority_granted=false"
