param(
  [string]$Prompt = "一个孤立的红色苹果，完整主体",
  [string]$Quality = "2K",
  [string]$Ratio = "1:1",
  [string]$NodeScript = "",
  [string]$OutputRoot = ""
)

$ErrorActionPreference = "Stop"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $NodeScript) { $NodeScript = Join-Path $scriptRoot "generate.mjs" }
if (-not $OutputRoot) { $OutputRoot = Join-Path $HOME "Pictures\fhl-image-gen\v0.3-transparent-alpha-20261105" }
$resolvedRoot = [System.IO.Path]::GetFullPath($OutputRoot)
if (Test-Path -LiteralPath $resolvedRoot) { throw "Output exists; refusing to overwrite: $resolvedRoot" }
New-Item -ItemType Directory -Force -Path $resolvedRoot | Out-Null

$models = @("gpt-image-2.5-flare", "gpt-image-2.5-sunburst")
$records = @()
foreach ($model in $models) {
  $modelRoot = Join-Path $resolvedRoot $model
  New-Item -ItemType Directory -Force -Path $modelRoot | Out-Null
  $logPath = Join-Path $modelRoot "diagnostic.log"
  Write-Host "START $model"
  & node $NodeScript `
    --fhl-transparent-alpha-test `
    --matrix-model $model `
    --prompt $Prompt `
    --quality $Quality `
    --ratio $Ratio `
    --output-dir $modelRoot 2>&1 | Tee-Object -FilePath $logPath
  $exitCode = $LASTEXITCODE
  $reportPath = Join-Path $modelRoot "transparent-alpha-report.json"
  if (Test-Path -LiteralPath $reportPath) {
    $report = Get-Content -LiteralPath $reportPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $records += [pscustomobject]@{
      model = $model
      exitCode = $exitCode
      classification = $report.classification
      status = $report.status
      path = $report.path
      dimensions = $report.dimensions
      colorType = $report.png.colorType
      hasAlphaChannel = $report.png.hasAlphaChannel
      transparentPixels = $report.png.transparentPixels
      opaquePixels = $report.png.opaquePixels
      minAlpha = $report.png.minAlpha
      maxAlpha = $report.png.maxAlpha
      report = $reportPath
      log = $logPath
    }
  } else {
    $records += [pscustomobject]@{ model = $model; exitCode = $exitCode; classification = "missing_report"; report = $reportPath; log = $logPath }
  }
}

$summary = [pscustomobject]@{
  createdAt = (Get-Date).ToUniversalTime().ToString("o")
  prompt = $Prompt
  quality = $Quality.ToUpperInvariant()
  ratio = $Ratio
  request = @{ background = "transparent"; output_format = "png"; response_format = "b64_json" }
  models = $records
}
$summaryPath = Join-Path $resolvedRoot "summary.json"
$summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $summaryPath -Encoding UTF8
Write-Host "SUMMARY: $summaryPath"
if (($records | Where-Object { $_.classification -ne "real_alpha_transparency" }).Count -gt 0) { exit 1 }
exit 0
