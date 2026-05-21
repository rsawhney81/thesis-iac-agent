param(
    [Parameter(Mandatory=$true)][string]$MetricsFile,
    [Parameter(Mandatory=$true)][string]$OutputDir
)

function SafeRead($path) {
    if (Test-Path $path) { Get-Content -Raw -Path $path -ErrorAction SilentlyContinue } else { return $null }
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$metrics = Get-Content -Raw -Path $MetricsFile | ConvertFrom-Json
$thesisMetrics = SafeRead (Join-Path $scriptDir '..\THESIS_SECTION_6_4_METRICS.md')
$thesisRealtime = SafeRead (Join-Path $scriptDir '..\THESIS_REALTIME_EVALUATION_SECTION.md')

$useCase = if ($metrics.use_case_id) { $metrics.use_case_id } else { "case-$(Get-Random -Maximum 10000)" }
$outFile = Join-Path $OutputDir ($useCase + '.md')

# Build simple case study markdown
$md = "# Case Study: $useCase`n`n"
$md += "## Deployment Summary`n`n"
$md += ($metrics.deployment_summary -replace '\r?\n', ' ') + "`n`n"
$md += "## Timeline`n`n"
$md += "- Start: $($metrics.start_time)`n"
$md += "- End: $($metrics.end_time)`n`n"
$md += "## Metrics`n`n"
$md += "| Metric | Value | Unit |`n|---|---:|---|`n"

foreach ($m in $metrics.metrics.PSObject.Properties) {
    $name = $m.Name
    $val = $m.Value
    $unit = ''
    # attempt to find unit from mapping
    $mappingPath = Join-Path $scriptDir '..\metrics_mapping.json'
    if (Test-Path $mappingPath) {
        $map = Get-Content -Raw -Path $mappingPath | ConvertFrom-Json
        $entry = $map.metrics | Where-Object { $_.id -eq $name }
        if ($entry) { $unit = $entry.unit }
    }
    if ($val -is [System.Collections.Hashtable] -or $val -is [System.Management.Automation.PSCustomObject]) {
        $valStr = ($val | ConvertTo-Json -Depth 5)
    } else {
        $valStr = $val.ToString()
    }
    $md += "| $name | $valStr | $unit |`n"
}

$md += "`n## Challenges`n`n"
if ($metrics.challenges) { foreach ($c in $metrics.challenges) { $md += "- $c`n" } } else { $md += "No challenges recorded.`n" }

if ($thesisMetrics) {
    $md += "`n---`n`n"
    $md += "## Thesis Metrics Mapping Reference`n`n"
    $md += '```' + "`n"
    $md += $thesisMetrics + "`n"
    $md += '```' + "`n"
}

if ($thesisRealtime) {
    $md += "`n---`n`n"
    $md += "## Real-time Evaluation Section Reference`n`n"
    $md += '```' + "`n"
    $md += $thesisRealtime + "`n"
    $md += '```' + "`n"
}

Set-Content -Path $outFile -Value $md -Encoding UTF8
Write-Host "Generated case study: $outFile"
exit 0
