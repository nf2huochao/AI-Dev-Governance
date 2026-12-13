# Shared by relay and memory validation. A local link does not prove authority.
function Resolve-ProjectEvidence([string]$Project, [string]$Ref, [string]$Property) {
    $project = $project.TrimEnd('\','/')
    if ([string]::IsNullOrWhiteSpace($ref) -or $ref.Contains(':')) { throw "EVIDENCE_PATH_OUTSIDE_PROJECT: $Property" }
    if ([IO.Path]::IsPathRooted($ref)) { throw "EVIDENCE_PATH_OUTSIDE_PROJECT: $Property" }
    $path = [IO.Path]::GetFullPath((Join-Path $project $ref))
    $prefix = $project.TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
    if (-not $path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw "EVIDENCE_PATH_OUTSIDE_PROJECT: $Property" }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "RELAY_EVIDENCE_NOT_FOUND: $Property" }
    $item = Get-Item -LiteralPath $path
    while ($item.FullName -ne $project) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "RELAY_EVIDENCE_LINK_FORBIDDEN: $Property" }
        $item = Get-Item -LiteralPath (Split-Path -Parent $item.FullName)
    }
    if ((Get-Item -LiteralPath $path).Length -eq 0) { throw "RELAY_EVIDENCE_EMPTY: $Property" }
    return $path
}
