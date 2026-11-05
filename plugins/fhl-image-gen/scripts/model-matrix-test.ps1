param(
  [string]$Prompt = "cat fishing",
  [int]$Concurrency = 40,
  [string]$NodeScript = "",
  [string]$OutputRoot = "",
  [string]$ContactSheetScript = ""
)

$ErrorActionPreference = "Stop"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $NodeScript) { $NodeScript = Join-Path $scriptRoot "generate.mjs" }
if (-not $OutputRoot) { $OutputRoot = Join-Path $HOME "Pictures\fhl-image-gen\v0.3-model-matrix-20261105" }
if (-not $ContactSheetScript) { $ContactSheetScript = Join-Path $scriptRoot "build_matrix_contact_sheet.py" }
$models = @("gpt-image-2.5-flare", "gpt-image-2.5-sunburst")
$qualities = @("2K", "4K")
$resolvedRoot = [System.IO.Path]::GetFullPath($OutputRoot)
New-Item -ItemType Directory -Force -Path $resolvedRoot | Out-Null
$jobs = @()
$summary = @()
$hadFailure = $false
$batchConcurrency = [Math]::Min(10, [Math]::Max(1, [Math]::Floor($Concurrency / 4)))
$slotsPerWorker = 2

try {
  foreach ($model in $models) {
    foreach ($quality in $qualities) {
      $batchRoot = Join-Path (Join-Path $resolvedRoot $model) $quality
      New-Item -ItemType Directory -Force -Path $batchRoot | Out-Null
      $stdoutPath = Join-Path $batchRoot "matrix.log"
      $stderrPath = Join-Path $batchRoot "matrix.error.log"
      $arguments = @(
        $NodeScript,
        "--fhl-model-matrix-test",
        "--matrix-model", $model,
        "--matrix-quality", $quality,
        "--matrix-concurrency", ([string]$batchConcurrency),
        "--matrix-slots-per-worker", ([string]$slotsPerWorker),
        "--prompt", $Prompt,
        "--output-dir", $batchRoot
      )
      $process = Start-Process -FilePath "node" -ArgumentList $arguments -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath -PassThru -WindowStyle Hidden
      $jobs += [pscustomobject]@{ Model = $model; Quality = $quality; Root = $batchRoot; Process = $process }
      Write-Host "START $model $quality pid=$($process.Id) batchConcurrency=$batchConcurrency slotsPerWorker=$slotsPerWorker"
    }
  }

  foreach ($job in $jobs) {
    # Wait on the original process handle before reading ExitCode. Wait-Process
    # can return while the Start-Process object still has stale state.
    try { $job.Process.WaitForExit() } catch { Wait-Process -Id $job.Process.Id -ErrorAction SilentlyContinue }
    try { $job.Process.Refresh() } catch {}
    $exitCode = try { $job.Process.ExitCode } catch { 1 }
    if ($exitCode -ne 0) { $hadFailure = $true }
    Write-Host "DONE $($job.Model) $($job.Quality) exit=$exitCode"
    $manifestPath = Join-Path $job.Root "manifest.json"
    $contactPath = Join-Path $job.Root "contact-sheet.png"
    if (Test-Path -LiteralPath $manifestPath) {
      & python $ContactSheetScript --manifest $manifestPath --output $contactPath --title "$($job.Model) $($job.Quality)" 2>&1 | Tee-Object -FilePath (Join-Path $job.Root "contact-sheet.log")
      if ($LASTEXITCODE -ne 0) { $hadFailure = $true }
      $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
      $summary += [pscustomobject]@{
        Model = $job.Model
        Quality = $job.Quality
        ExitCode = $exitCode
        OutputRoot = $job.Root
        Manifest = $manifestPath
        ContactSheet = $contactPath
        Counts = $manifest.counts
      }
    } else {
      $hadFailure = $true
      $summary += [pscustomobject]@{ Model = $job.Model; Quality = $job.Quality; ExitCode = $exitCode; OutputRoot = $job.Root; Manifest = $null; ContactSheet = $null; Counts = $null }
    }
  }
} finally {
  $restoreLog = Join-Path $resolvedRoot "restore-model.log"
  & node $NodeScript --set-image-model gpt-image-2 2>&1 | Tee-Object -FilePath $restoreLog
  if ($LASTEXITCODE -ne 0) { $hadFailure = $true }
}

$summaryPath = Join-Path $resolvedRoot "matrix-summary.json"
$summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $summaryPath -Encoding UTF8
Write-Host "SUMMARY: $summaryPath"
Write-Host "OUTPUT: $resolvedRoot"
if ($hadFailure) { exit 1 }
exit 0
