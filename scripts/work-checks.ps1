# Deterministic checks only. No fetching, execution of expressions or external actions.
function Read-WorkBasis($Project,$Rule,$Event,$Receipt) {
    $src=Read-QualityFile $Project $Event $Receipt "source_$($Rule.id)" $Rule.source_ref
    if ($Rule.method -eq 'SOURCE_EXCERPT') {
        $day=[datetime]::MinValue
        if ($Rule.source_url -notmatch '^https://\S+$' -or
            ![datetime]::TryParseExact([string]$Rule.as_of,'yyyy-MM-dd',[cultureinfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$day) -or
            $day -gt [datetime]::Today) { throw 'WORK_SOURCE_DATE_OR_URL' }
        if (!$src.Contains($Rule.expected)) { throw 'WORK_SOURCE_MISMATCH' }
    } elseif ($Rule.method -eq 'COPY_RULES') {
        foreach ($field in 'required','forbidden') {
            if ($Rule.$field -isnot [array] -or !$Rule.$field.Count) { throw 'WORK_COPY_RULES_REQUIRED' }
            foreach ($phrase in $Rule.$field) {
                if ($phrase -isnot [string] -or !$phrase.Trim()) { throw 'WORK_COPY_RULES_REQUIRED' }
                if ($field -eq 'required' -and !$src.Contains($phrase)) { throw 'WORK_ATTRIBUTE_UNSUPPORTED' }
            }
        }
    } else {
        $data=$src | ConvertFrom-Json
        if ($data -isnot [pscustomobject] -or $Rule.field -isnot [string] -or !$Rule.field.Trim() -or
            $Rule.unit -isnot [string] -or !$Rule.unit.Trim() -or $Rule.assumption -isnot [string] -or !$Rule.assumption.Trim()) { throw 'WORK_INPUT_INVALID' }
        $value=$data.($Rule.field)
        foreach ($n in $value,$Rule.factor) {
            if (($n -isnot [int] -and $n -isnot [long]) -or $n -lt 0) { throw 'WORK_UNSIGNED_INTEGER_REQUIRED' }
        }
        $total=([decimal]$value * [decimal]$Rule.factor).ToString([cultureinfo]::InvariantCulture)
        if (!$Rule.expected.Equals("$total $($Rule.unit)")) { throw 'WORK_CALCULATION_MISMATCH' }
    }
}

function Test-WorkOutput($Rule,[string]$Text) {
    if ($Rule.method -eq 'COPY_RULES') {
        foreach ($phrase in $Rule.required) {
            if (!$Text.Contains($phrase)) { throw 'WORK_ATTRIBUTE_MISSING' }
        }
        foreach ($phrase in $Rule.forbidden) {
            if ($Text.IndexOf($phrase,[StringComparison]::OrdinalIgnoreCase) -ge 0) { throw 'WORK_PROHIBITED_CLAIM' }
        }
    } elseif ($Rule.method -eq 'SOURCE_EXCERPT') {
        if (!$Text.Contains($Rule.source_url) -or !$Text.Contains($Rule.as_of) -or !$Text.Contains($Rule.expected)) { throw 'WORK_CITATION_MISSING' }
    } elseif (!$Text.Equals($Rule.expected)) { throw 'WORK_OUTPUT_OR_UNIT_MISMATCH' }
}
