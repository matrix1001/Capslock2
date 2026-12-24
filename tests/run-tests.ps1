# Regression runner for Capslock2 (Windows PowerShell 5.1+ or PowerShell 7+).
# Default: powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1
#   Runs /validate, the four structural gates, and the safe tests under tests/unit.
# Completion only: add -IncludeDesktop
#   Also runs tests\desktop: tests that may show full-screen overlays, modal
#   dialogs or visible popups, or that replace the shared clipboard. These can
#   briefly make the desktop unusable, so they are intentionally opt-in.
#
# Every AHK invocation gets /ErrorStdOut so load/runtime errors are text, not a
# modal dialog, and runs as a directly started child process with captured
# stdout/stderr. A timeout kills the whole process tree and waits for it.
# Any "==> Warning:" line fails the run; so does an ERROR/FAIL line in a
# test's result file. A unit test passes only when its freshly written result
# file starts with "RUN <test>.ahk", has exactly one terminal
# "DONE <executed assertions>" line with a positive count, and no lines after
# DONE.
param(
    [int]$TimeoutSeconds = 60,
    [switch]$IncludeDesktop
)

$root = Split-Path -Parent $PSScriptRoot
$ahk = $env:AHK_EXE
if (-not $ahk -or -not (Test-Path -LiteralPath $ahk)) {
    $ahk = 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe'
}
if (-not (Test-Path -LiteralPath $ahk)) {
    $cmd = Get-Command AutoHotkey64.exe -ErrorAction SilentlyContinue
    if (-not $cmd) { throw 'AutoHotkey v2 (AutoHotkey64.exe) not found' }
    $ahk = $cmd.Source
}

function Get-DescendantProcessIds([int]$ParentId) {
    $found = @()
    try {
        $children = @(Get-CimInstance -ClassName Win32_Process -Filter "ParentProcessId = $ParentId" -ErrorAction Stop)
        foreach ($child in $children) {
            $childId = [int]$child.ProcessId
            $found += $childId
            $found += @(Get-DescendantProcessIds -ParentId $childId)
        }
    } catch {
    }
    return $found
}

function Stop-ProcessTree([System.Diagnostics.Process]$Target) {
    if ($Target.HasExited) { return $true }
    $tree = @(Get-DescendantProcessIds -ParentId $Target.Id)
    # /T walks the tree as it exists now; /F makes sure a hung process cannot
    # sit on a confirmation prompt. The .NET calls below cover a failed
    # taskkill and confirm every recorded descendant is really gone.
    try {
        & "$env:SystemRoot\System32\taskkill.exe" /PID $Target.Id /T /F 2>&1 | Out-Null
    } catch {
    }
    $gone = $Target.WaitForExit(5000)
    if (-not $gone) {
        try { $Target.Kill() } catch {}
        $gone = $Target.WaitForExit(5000)
    }
    $deadline = (Get-Date).AddSeconds(5)
    foreach ($childId in $tree) {
        while ($true) {
            $alive = Get-Process -Id $childId -ErrorAction SilentlyContinue
            if (-not $alive) { break }
            try { $alive.Kill() } catch {}
            if ((Get-Date) -ge $deadline) {
                $gone = $false
                break
            }
            Start-Sleep -Milliseconds 50
        }
    }
    return $gone
}

function Invoke-Ahk([string]$Script, [string[]]$Arguments = @()) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $ahk
    $argList = @($Arguments) + @('/ErrorStdOut', ('"' + $Script + '"'))
    $psi.Arguments = ($argList -join ' ')
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    try {
        [void]$proc.Start()
    } catch {
        return @{ Ok = $false; Detail = 'failed to start: ' + $_.Exception.Message; Code = $null; Output = ''; StdOut = ''; StdErr = ''; TimedOut = $false }
    }
    $outTask = $proc.StandardOutput.ReadToEndAsync()
    $errTask = $proc.StandardError.ReadToEndAsync()
    $timeoutMs = [Math]::Max(1, $TimeoutSeconds) * 1000
    if (-not $proc.WaitForExit($timeoutMs)) {
        $procId = $proc.Id
        $stopped = Stop-ProcessTree $proc
        # Drain the redirected pipes so no stream reader is left pending.
        [void]$outTask.Wait(2000)
        [void]$errTask.Wait(2000)
        try { $proc.Dispose() } catch {}
        $detail = "timeout after ${TimeoutSeconds}s"
        if ($stopped) { $detail += ' (process tree stopped)' }
        else { $detail += ' (process tree stop not confirmed, pid ' + $procId + ')' }
        return @{ Ok = $false; Detail = $detail; Code = $null; Output = ''; StdOut = ''; StdErr = ''; TimedOut = $true }
    }
    # The parameterless WaitForExit flushes redirected output after the
    # timeout overload has already observed the exit.
    $proc.WaitForExit()
    [void]$outTask.Wait(5000)
    [void]$errTask.Wait(5000)
    $stdout = ''
    $stderr = ''
    if ($outTask.Status -eq [System.Threading.Tasks.TaskStatus]::RanToCompletion) { $stdout = [string]$outTask.Result }
    if ($errTask.Status -eq [System.Threading.Tasks.TaskStatus]::RanToCompletion) { $stderr = [string]$errTask.Result }
    $code = $proc.ExitCode
    $proc.Dispose()
    $output = $stdout
    if ($stderr -ne '') {
        if ($output -ne '' -and -not $output.EndsWith("`n")) { $output += "`n" }
        $output += $stderr
    }
    $ok = ($code -eq 0)
    $detail = "exit $code"
    if ($output -match '==> Warning:') {
        $ok = $false
        $detail = 'warning output: ' + (($output -split "\r?\n" | Where-Object { $_ -match '==> Warning:' } | Select-Object -First 1).Trim())
    } elseif ($output -match '(?m)^ERROR ') {
        $ok = $false
        $detail = (($output -split "\r?\n" | Where-Object { $_ -match '^ERROR ' } | Select-Object -First 1).Trim())
    }
    return @{ Ok = $ok; Detail = $detail; Code = $code; Output = $output; StdOut = $stdout; StdErr = $stderr; TimedOut = $false }
}

function Test-UnitResult([string]$ResultPath, [string]$ScriptName) {
    if (-not (Test-Path -LiteralPath $ResultPath)) {
        return [pscustomobject]@{ Ok = $false; Detail = 'missing result file'; Tail = ''; Assertions = 0 }
    }
    $lines = @([System.IO.File]::ReadAllLines($ResultPath, [System.Text.Encoding]::UTF8))
    if ($lines.Count -eq 0 -or (($lines -join '').Trim() -eq '')) {
        return [pscustomobject]@{ Ok = $false; Detail = 'empty result file'; Tail = ''; Assertions = 0 }
    }
    $tail = (@($lines | Select-Object -Last 3) -join ' / ').Trim()
    $fail = {
        param($reason)
        [pscustomobject]@{ Ok = $false; Detail = $reason; Tail = $tail; Assertions = 0 }
    }
    if ($lines[0] -cne ('RUN ' + $ScriptName)) {
        return & $fail ("missing fresh RUN header (first line: '" + $lines[0] + "')")
    }
    $bad = @($lines | Where-Object { $_ -match '^(ERR|FAIL|ERROR)\b' -or $_ -match '^FAILED\b' })
    if ($bad.Count -gt 0) {
        return & $fail ('result: ' + $bad[0].Trim())
    }
    $done = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^DONE(\s|$)') { $done += $i }
    }
    if ($done.Count -eq 0) {
        return & $fail 'missing terminal DONE'
    }
    if ($done.Count -gt 1) {
        return & $fail 'multiple DONE lines'
    }
    if ($done[0] -ne $lines.Count - 1) {
        return & $fail ('content after DONE: ' + $lines[$done[0] + 1])
    }
    if ($lines[$done[0]] -notmatch '^DONE (\d+)$') {
        return & $fail 'DONE without executed-assertion count'
    }
    $assertions = [int]([regex]::Match($lines[$done[0]], '^DONE (\d+)$').Groups[1].Value)
    if ($assertions -le 0) {
        return & $fail 'zero assertions executed'
    }
    return [pscustomobject]@{ Ok = $true; Detail = ''; Tail = $tail; Assertions = $assertions }
}

$sourceFiles = @((Join-Path $root 'capslock2.ahk')) + @(Get-ChildItem (Join-Path $root 'lib') -Recurse -Filter '*.ahk' | ForEach-Object { $_.FullName })

function Test-Structural([string]$Name, [string]$Pattern, [string[]]$Allowed = @()) {
    $hits = @(Select-String -Path $sourceFiles -Pattern $Pattern | Where-Object { $Allowed -notcontains $_.Path })
    if ($hits.Count -eq 0) {
        return [pscustomobject]@{ Name = $Name; Ok = $true; Detail = '' }
    }
    $first = $hits[0]
    return [pscustomobject]@{ Name = $Name; Ok = $false; Detail = ((Split-Path $first.Path -Leaf) + ':' + $first.LineNumber + ': ' + $first.Line.Trim()) }
}

function Test-BareDllCall {
    # DllCall resolves an unprefixed name only through User32, Kernel32,
    # ComCtl32 and Gdi32. Anything else (advapi32's GetTokenInformation, for
    # example) throws "Call to nonexistent function" at runtime, so a green
    # suite could hide a broken path until it happens to run. Resolve every
    # bare name against those four modules and fail on a miss.
    $hits = @(Select-String -Path $sourceFiles -Pattern 'DllCall\("([A-Za-z_][A-Za-z0-9_]*)"' -AllMatches)
    $names = @($hits | ForEach-Object { $_.Matches } | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
    $name = 'structure/dllcall-implicit'
    if ($names.Count -eq 0) {
        return [pscustomobject]@{ Name = $name; Ok = $true; Detail = '' }
    }
    if (-not ('Capslock2.DllGate' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

namespace Capslock2 {
    public static class DllGate {
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        public static extern IntPtr LoadLibraryW(string name);
        [DllImport("kernel32.dll", CharSet = CharSet.Ansi, SetLastError = true)]
        public static extern IntPtr GetProcAddress(IntPtr module, string name);
    }
}
'@
    }
    $modules = @{}
    foreach ($dll in @('kernel32', 'user32', 'gdi32', 'comctl32')) {
        $modules[$dll] = [Capslock2.DllGate]::LoadLibraryW("$dll.dll")
    }
    $missing = @()
    foreach ($fn in $names) {
        $found = $false
        foreach ($dll in $modules.Keys) {
            if ($modules[$dll] -ne [IntPtr]::Zero -and [Capslock2.DllGate]::GetProcAddress($modules[$dll], $fn) -ne [IntPtr]::Zero) {
                $found = $true
                break
            }
        }
        if (-not $found) {
            $missing += $fn
        }
    }
    if ($missing.Count -gt 0) {
        return [pscustomobject]@{ Name = $name; Ok = $false; Detail = 'no DLL prefix and not exported by kernel32/user32/gdi32/comctl32: ' + ($missing -join ', ') }
    }
    return [pscustomobject]@{ Name = $name; Ok = $true; Detail = '' }
}

$results = @()

$v = Invoke-Ahk (Join-Path $root 'capslock2.ahk') @('/validate')
$results += [pscustomobject]@{ Name = 'validate'; Ok = $v.Ok; Detail = $v.Detail }
$results += Test-Structural 'structure/timers' 'SetTimer\s*\(' @((Join-Path $root 'lib\app\tasks.ahk'))
$results += Test-Structural 'structure/hotkeys' '(?<![\w])Hot(key|If)\s*\(' @((Join-Path $root 'lib\app\hotkeys.ahk'))
$results += Test-Structural 'structure/no-runwait' 'RunWait'
$results += Test-BareDllCall

$testFiles = @()
foreach ($file in (Get-ChildItem (Join-Path $PSScriptRoot 'unit') -Filter '*-test.ahk' -ErrorAction SilentlyContinue | Sort-Object Name)) {
    $testFiles += [pscustomobject]@{ Script = $file; Name = 'unit/' + $file.Name }
}
$desktopFiles = @(Get-ChildItem (Join-Path $PSScriptRoot 'desktop') -Filter '*-test.ahk' -ErrorAction SilentlyContinue | Sort-Object Name)
if ($IncludeDesktop) {
    foreach ($file in $desktopFiles) {
        $testFiles += [pscustomobject]@{ Script = $file; Name = 'desktop/' + $file.Name }
    }
}

foreach ($item in $testFiles) {
    $file = $item.Script
    $resultPath = Join-Path $file.DirectoryName ($file.Name + '.result.txt')
    if (Test-Path -LiteralPath $resultPath) { Remove-Item -LiteralPath $resultPath -Force }

    $r = Invoke-Ahk $file.FullName
    $name = $item.Name
    if ($r.TimedOut -or $null -eq $r.Code) {
        $results += [pscustomobject]@{ Name = $name; Ok = $false; Detail = $r.Detail }
        continue
    }
    $check = Test-UnitResult $resultPath $file.Name
    if (-not $check.Ok) {
        $detail = $check.Detail
        if ($check.Detail -eq 'missing result file' -or $check.Detail -eq 'empty result file') {
            $detail += " ($($r.Detail))"
            $outLines = @(([string]$r.Output) -split "\r?\n" | Where-Object { $_.Trim() -ne '' })
            if ($outLines.Count -gt 0) { $detail += ' | output-tail: ' + $outLines[-1].Trim() }
        } elseif ($check.Tail) {
            $detail += ' | result-tail: ' + $check.Tail
        }
        $results += [pscustomobject]@{ Name = $name; Ok = $false; Detail = $detail }
        continue
    }
    $ok = $r.Ok
    $detail = $r.Detail
    if (-not $ok -and $check.Tail) {
        $detail += ' | result-tail: ' + $check.Tail
    }
    $results += [pscustomobject]@{ Name = $name; Ok = $ok; Detail = $detail }
}

$failed = 0
foreach ($r in $results) {
    if ($r.Ok) {
        Write-Host ("PASS  {0}" -f $r.Name) -ForegroundColor Green
    } else {
        Write-Host ("FAIL  {0}  ({1})" -f $r.Name, $r.Detail) -ForegroundColor Red
        $failed++
    }
}

Write-Host ''
if ($failed -eq 0) {
    Write-Host ("All {0} checks passed." -f $results.Count) -ForegroundColor Green
    if (-not $IncludeDesktop -and $desktopFiles.Count -gt 0) {
        Write-Host ("Desktop tests skipped: {0}. Run with -IncludeDesktop when work is finished." -f $desktopFiles.Count) -ForegroundColor DarkYellow
    }
    exit 0
}
Write-Host ("{0} of {1} checks failed." -f $failed, $results.Count) -ForegroundColor Red
exit 1
