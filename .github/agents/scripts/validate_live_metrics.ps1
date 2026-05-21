param(
    [string]$MappingPath = "$PSScriptRoot\..\metrics_mapping.json",
    [string]$MetricsFile
)

function Get-JsonValue($obj, $path) {
    if (-not $path) { return $obj }
    $parts = $path -split '\.'
    $cur = $obj
    foreach ($p in $parts) {
        if ($cur -eq $null) { return $null }
        if ($cur -is [System.Collections.IEnumerable] -and -not ($cur -is [string])) {
            # indexing not supported; return null
            return $null
        }
        try {
            $cur = $cur.$p
        } catch {
            return $null
        }
    }
    return $cur
}

if (-not (Test-Path $MappingPath)) {
    Write-Error "Mapping file not found: $MappingPath"
    exit 2
}

if (-not $MetricsFile) {
    Write-Error "Please supply -MetricsFile <path>"
    exit 2
}

if (-not (Test-Path $MetricsFile)) {
    Write-Error "Metrics file not found: $MetricsFile"
    exit 2
}

$mappingJson = Get-Content -Raw -Path $MappingPath | ConvertFrom-Json
$metricsJson = Get-Content -Raw -Path $MetricsFile | ConvertFrom-Json

$failures = @()

foreach ($m in $mappingJson.metrics) {
    $id = $m.id
    $path = $m.json_path
    $value = Get-JsonValue $metricsJson $path

    if ($null -eq $value) {
        $failures += "Missing metric '$id' at path '$path'"
        continue
    }

    # basic validations
    if ($m.validation) {
        $valrule = $m.validation
        switch -Regex ($valrule) {
            "<=\s*(\d+)" {
                $limit = [int]$matches[1]
                if (-not ([double]$value -le $limit)) { $failures += "Metric '$id' value $value > $limit" }
                break
            }
            "integer\s*>=?\s*0" {
                if (-not ($value -is [int] -or ($value -is [long] -or ($value -is [double] -and ($value -as [int] -eq $value)))) ) { $failures += "Metric '$id' is not integer >= 0 (value: $value)" }
                elseif ([int]$value -lt 0) { $failures += "Metric '$id' is < 0 (value: $value)" }
                break
            }
            "boolean" {
                if (-not ($value -is [bool])) { $failures += "Metric '$id' is not boolean (value: $value)" }
                break
            }
            "1..10" {
                $num = [double]$value
                if ($num -lt 1 -or $num -gt 10) { $failures += "Metric '$id' out of range 1..10 (value: $value)" }
                break
            }
            "all values >= 0" {
                # expect hashtable or object
                $bad = @()
                foreach ($k in ($value | Get-Member -MemberType NoteProperty | Select-Object -ExpandProperty Name)) {
                    $v = $value.$k
                    if (-not ([double]$v -ge 0)) { $bad += ("{0}:{1}" -f $k, $v) }
                }
                if ($bad.Count -gt 0) { $failures += "Metric '$id' has negative values: $($bad -join ', ')" }
                break
            }
            default {
                # no structured rule; check allowed_values if present
                if ($m.allowed_values) {
                    if (-not ($m.allowed_values -contains $value)) { $failures += "Metric '$id' value '$value' not in allowed values: $($m.allowed_values -join ', ')" }
                }
            }
        }
    } elseif ($m.allowed_values) {
        if (-not ($m.allowed_values -contains $value)) { $failures += "Metric '$id' value '$value' not in allowed values: $($m.allowed_values -join ', ')" }
    }
}

if ($failures.Count -eq 0) {
    Write-Host "Validation PASSED: All metrics conform to mapping." -ForegroundColor Green
    exit 0
} else {
    Write-Host "Validation FAILED: $($failures.Count) issue(s) found." -ForegroundColor Red
    foreach ($f in $failures) { Write-Host " - $f" }
    exit 2
}
