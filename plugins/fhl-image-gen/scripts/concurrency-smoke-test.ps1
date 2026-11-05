param(
  [string]$Prompt = "一只钓鱼的猫",
  [int]$ConcurrencyTarget = 40,
  [int]$BatchConcurrency = 10,
  [string]$Quality = "2K",
  [string]$Ratio = "1:1",
  [string]$NodeScript = "",
  [string]$OutputRoot = ""
)

$ErrorActionPreference = "Stop"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $NodeScript) { $NodeScript = Join-Path $scriptRoot "generate.mjs" }
if (-not $OutputRoot) { $OutputRoot = Join-Path $HOME "Pictures\fhl-image-gen\v0.3-concurrency-smoke-20261105" }

$target = [Math]::Max(1, $ConcurrencyTarget)
$resolvedRoot = [System.IO.Path]::GetFullPath($OutputRoot)
New-Item -ItemType Directory -Force -Path $resolvedRoot | Out-Null

$config = (& node $NodeScript --get-config | ConvertFrom-Json)
$fixedModel = [string]$config.imageModel
if (-not $fixedModel) { throw "Unable to resolve the current fixed image model." }
$workerCapacity = [Math]::Max(1, [int]$config.enabledWorkerCount)
$requestedPerBatch = [Math]::Min(10, [Math]::Max(1, $BatchConcurrency))
# The normal queue caps concurrency at enabled worker count. Use more processes
# so the requested total is real rather than merely a dispatcher target.
$perBatch = [Math]::Min($requestedPerBatch, $workerCapacity)
$batchCount = [Math]::Ceiling($target / $perBatch)

$jobs = @()
for ($batchIndex = 0; $batchIndex -lt $batchCount; $batchIndex++) {
  $remaining = $target - ($batchIndex * $perBatch)
  $taskCount = [Math]::Min($perBatch, $remaining)
  $batchName = "batch-{0:D2}" -f ($batchIndex + 1)
  $batchRoot = Join-Path $resolvedRoot $batchName
  New-Item -ItemType Directory -Force -Path $batchRoot | Out-Null
  $stdoutPath = Join-Path $batchRoot "stdout.log"
  $stderrPath = Join-Path $batchRoot "stderr.log"
  $arguments = @($NodeScript, "--batch-inline")
  for ($taskIndex = 0; $taskIndex -lt $taskCount; $taskIndex++) { $arguments += $Prompt }
  $arguments += @(
    "--quality", $Quality,
    "--ratio", $Ratio,
    "--concurrency", ([string]$perBatch),
    "--no-adaptive",
    "--output-dir", $batchRoot
  )
  $process = Start-Process -FilePath "node" -ArgumentList $arguments -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath -PassThru -WindowStyle Hidden
  $jobs += [pscustomobject]@{ Name = $batchName; Root = $batchRoot; Process = $process; Planned = $taskCount }
  Write-Host "START $batchName pid=$($process.Id) tasks=$taskCount concurrency=$perBatch"
}

$records = @()
foreach ($job in $jobs) {
  try { $job.Process.WaitForExit() } catch { Wait-Process -Id $job.Process.Id -ErrorAction SilentlyContinue }
  try { $job.Process.Refresh() } catch {}
  $exitCode = try { $job.Process.ExitCode } catch { 1 }
  $stdout = if (Test-Path -LiteralPath (Join-Path $job.Root "stdout.log")) { Get-Content (Join-Path $job.Root "stdout.log") -Raw } else { "" }
  $pngCount = @(Get-ChildItem -LiteralPath $job.Root -Filter "*.png" -File -ErrorAction SilentlyContinue).Count
  $doneMatch = [regex]::Match($stdout, "Done:\s*(\d+)\s*/\s*(\d+)\s*in\s*([0-9.]+)s")
  $retryMatch = [regex]::Match($stdout, "Retries:\s*(\d+)")
  $done = if ($doneMatch.Success) { [int]$doneMatch.Groups[1].Value } else { 0 }
  $total = if ($doneMatch.Success) { [int]$doneMatch.Groups[2].Value } else { $job.Planned }
  $elapsedSeconds = if ($doneMatch.Success) { [double]$doneMatch.Groups[3].Value } else { $null }
  $retries = if ($retryMatch.Success) { [int]$retryMatch.Groups[1].Value } else { $null }
  $records += [pscustomobject]@{
    batch = $job.Name
    pid = $job.Process.Id
    model = $fixedModel
    quality = $Quality.ToUpperInvariant()
    ratio = $Ratio
    requestedTasks = $job.Planned
    completed = $done
    reportedTotal = $total
    pngFiles = $pngCount
    exitCode = $exitCode
    retries = $retries
    elapsedSeconds = $elapsedSeconds
    peakConcurrencyTarget = $perBatch
    stdout = (Join-Path $job.Root "stdout.log")
    stderr = (Join-Path $job.Root "stderr.log")
  }
  Write-Host "DONE $($job.Name) exit=$exitCode completed=$done/$total png=$pngCount elapsed=$elapsedSeconds retries=$retries"
}

$summary = [pscustomobject]@{
  createdAt = (Get-Date).ToUniversalTime().ToString("o")
  prompt = $Prompt
  model = $fixedModel
  quality = $Quality.ToUpperInvariant()
  ratio = $Ratio
  concurrencyTarget = $target
  batchConcurrency = $perBatch
  workerCapacityPerProcess = $workerCapacity
  batchCount = $batchCount
  configuredWorkers = $config.enabledWorkerCount
  totalRequested = ($records | Measure-Object -Property requestedTasks -Sum).Sum
  totalCompleted = ($records | Measure-Object -Property completed -Sum).Sum
  totalPngFiles = ($records | Measure-Object -Property pngFiles -Sum).Sum
  totalRetries = ($records | Where-Object { $null -ne $_.retries } | Measure-Object -Property retries -Sum).Sum
  batches = $records
}
$summaryPath = Join-Path $resolvedRoot "summary.json"
$summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $summaryPath -Encoding UTF8
Write-Host "SUMMARY: $summaryPath"
if ($summary.totalCompleted -ne $summary.totalRequested -or $summary.totalPngFiles -ne $summary.totalRequested -or ($records | Where-Object { $_.exitCode -ne 0 })) { exit 1 }
exit 0
