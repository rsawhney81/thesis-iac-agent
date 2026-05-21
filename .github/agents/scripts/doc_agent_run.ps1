param(
    [Parameter(Mandatory=$true)][string]$MetricsFile
)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$validateScript = Join-Path $scriptDir 'validate_live_metrics.ps1'
$generatorScript = Join-Path $scriptDir 'generate_case_study_from_metrics.ps1'

if (-not (Test-Path $validateScript)) {
    Write-Error "Validator script not found: $validateScript"
    exit 2
}
if (-not (Test-Path $generatorScript)) {
    Write-Error "Generator script not found: $generatorScript"
    exit 2
}
if (-not (Test-Path $MetricsFile)) {
    Write-Error "Metrics file not found: $MetricsFile"
    exit 2
}

Write-Host "Step 1/2: Validating metrics file $MetricsFile"
& powershell -NoProfile -ExecutionPolicy Bypass -File $validateScript -MetricsFile $MetricsFile
if ($LASTEXITCODE -ne 0) {
    Write-Error "Metrics validation failed (exit $LASTEXITCODE). Aborting."
    exit $LASTEXITCODE
}

Write-Host "Step 2/2: Generating case study report"
$reportDir = Join-Path $scriptDir '..\reports'
if (-not (Test-Path $reportDir)) { New-Item -ItemType Directory -Path $reportDir | Out-Null }
& powershell -NoProfile -ExecutionPolicy Bypass -File $generatorScript -MetricsFile $MetricsFile -OutputDir $reportDir
exit $LASTEXITCODE
