# Runs the hermetic performance baseline and records peak working set / CPU
# alongside the in-process timings. Developer-only; no product telemetry.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$ahk = $env:AHK_EXE
if (-not $ahk -or -not (Test-Path -LiteralPath $ahk)) {
    $ahk = 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe'
}
if (-not (Test-Path -LiteralPath $ahk)) { throw 'AutoHotkey v2 (AutoHotkey64.exe) not found' }
$bench = Join-Path $PSScriptRoot 'performance-baseline.ahk'
$rawPath = Join-Path $root 'temp\performance-baseline.raw.json'
$fullPath = Join-Path $root 'temp\performance-baseline.json'
if (Test-Path -LiteralPath $rawPath) { Remove-Item -LiteralPath $rawPath -Force }

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $ahk
$psi.Arguments = '/ErrorStdOut "' + $bench + '"'
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$proc = New-Object System.Diagnostics.Process
$proc.StartInfo = $psi
[void]$proc.Start()
$outTask = $proc.StandardOutput.ReadToEndAsync()
$errTask = $proc.StandardError.ReadToEndAsync()
$peakBytes = 0L
$lastCpuMs = 0.0
$deadline = [datetime]::UtcNow.AddSeconds(90)
while (-not $proc.HasExited) {
    try {
        $proc.Refresh()
        if ($proc.WorkingSet64 -gt $peakBytes) { $peakBytes = $proc.WorkingSet64 }
        $lastCpuMs = $proc.TotalProcessorTime.TotalMilliseconds
    } catch {
    }
    if ([datetime]::UtcNow -gt $deadline) {
        try { $proc.Kill() } catch {}
        throw 'performance baseline timed out'
    }
    Start-Sleep -Milliseconds 50
}
$proc.WaitForExit()
[void]$outTask.Wait(5000)
[void]$errTask.Wait(5000)
$stdout = if ($outTask.Status -eq 'RanToCompletion') { [string]$outTask.Result } else { '' }
$stderr = if ($errTask.Status -eq 'RanToCompletion') { [string]$errTask.Result } else { '' }
$code = $proc.ExitCode
$proc.Dispose()
if ($stdout.Trim() -ne '') { Write-Host $stdout.Trim() }
if ($stderr.Trim() -ne '') { Write-Host $stderr.Trim() }
if ($code -ne 0) { throw "performance baseline failed with exit $code" }
if ($stdout -match '==> Warning:' -or $stderr -match '==> Warning:') { throw 'performance baseline produced AHK warnings' }
if (-not (Test-Path -LiteralPath $rawPath)) { throw 'performance baseline produced no raw result' }
$metrics = Get-Content -LiteralPath $rawPath -Raw -Encoding UTF8 | ConvertFrom-Json
$record = [ordered]@{
    timestamp = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ssK')
    os = [Environment]::OSVersion.VersionString
    cpu = $env:PROCESSOR_IDENTIFIER
    logicalProcessors = [Environment]::ProcessorCount
    autoHotkey = (Get-Item -LiteralPath $ahk).VersionInfo.ProductVersion
    peakWorkingSetMB = [math]::Round($peakBytes / 1MB, 1)
    totalCpuMs = [math]::Round($lastCpuMs, 1)
    metrics = $metrics
}
$json = $record | ConvertTo-Json -Depth 5
[System.IO.File]::WriteAllText($fullPath, $json + "`n", (New-Object System.Text.UTF8Encoding($false)))
Write-Host $json
