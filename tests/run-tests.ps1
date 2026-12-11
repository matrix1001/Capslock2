# Regression runner for Capslock2 (Windows PowerShell 5.1+ or PowerShell 7+).
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1
#
# Every AHK invocation gets /ErrorStdOut so load/runtime errors are text, not a
# modal dialog. Any "==> Warning:" line fails the run; so does an ERROR/FAIL line
# in a test's result file.
param(
    [int]$TimeoutSeconds = 60
)

$root = Split-Path -Parent $PSScriptRoot
$ahk = $env:AHK_EXE
if (-not $ahk -or -not (Test-Path $ahk)) {
    $ahk = 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe'
}
if (-not (Test-Path $ahk)) {
    $cmd = Get-Command AutoHotkey64.exe -ErrorAction SilentlyContinue
    if (-not $cmd) { throw 'AutoHotkey v2 (AutoHotkey64.exe) not found' }
    $ahk = $cmd.Source
}

function Invoke-Ahk([string]$Script, [string[]]$Arguments = @()) {    $job = Start-Job -ScriptBlock {
        param($exe, $file, $args0)
        $all = @($args0) + @('/ErrorStdOut', ('"' + $file + '"'))
        $line = '"' + $exe + '" ' + ($all -join ' ')
        $out = & cmd.exe /c $line 2>&1 | Out-String
        $code = $LASTEXITCODE
        [pscustomobject]@{ Code = $code; Output = $out }
    } -ArgumentList $ahk, $Script, $Arguments
    $done = $job | Wait-Job -Timeout $TimeoutSeconds
    if (-not $done) {
        Stop-Job $job
        Remove-Job $job -Force
        return @{ Ok = $false; Detail = "timeout after ${TimeoutSeconds}s" }
    }
    $result = @(Receive-Job $job)[-1]
    Remove-Job $job -Force
    $code = $result.Code
    $output = [string]$result.Output
    $ok = ($code -eq 0)
    $detail = "exit $code"
    if ($output -match '==> Warning:') {
        $ok = $false
        $detail = 'warning output: ' + (($output -split "`n" | Where-Object { $_ -match '==> Warning:' } | Select-Object -First 1).Trim())
    } elseif ($output -match '(?m)^ERROR ') {
        $ok = $false
        $detail = (($output -split "`n" | Where-Object { $_ -match '^ERROR ' } | Select-Object -First 1).Trim())
    }
    return @{ Ok = $ok; Detail = $detail }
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
$results += Test-Structural 'structure/no-engine' 'Engine\.Instance'
$results += Test-Structural 'structure/timers' 'SetTimer\s*\(' @((Join-Path $root 'lib\app\tasks.ahk'))
$results += Test-Structural 'structure/hotkeys' '(?<![\w])Hot(key|If)\s*\(' @((Join-Path $root 'lib\app\hotkeys.ahk'))
$results += Test-Structural 'structure/no-runwait' 'RunWait'
$results += Test-BareDllCall

foreach ($file in (Get-ChildItem (Join-Path $PSScriptRoot 'unit') -Filter '*-test.ahk' -ErrorAction SilentlyContinue | Sort-Object Name)) {
    $resultPath = Join-Path $file.DirectoryName ($file.Name + '.result.txt')
    if (Test-Path $resultPath) { Remove-Item $resultPath -Force }

    $r = Invoke-Ahk $file.FullName
    $ok = $r.Ok
    $detail = $r.Detail
    if (Test-Path $resultPath) {
        $bad = Select-String -Path $resultPath -Pattern '^(ERR|FAIL|ERROR)\b'
        if ($bad) {
            $ok = $false
            $detail = 'result: ' + $bad[0].Line.Trim()
        } elseif (-not $ok) {
            $tail = @(Get-Content $resultPath -Tail 3)
            $detail = "$detail | result-tail: " + ($tail -join ' / ')
        }
    }
    $results += [pscustomobject]@{ Name = 'unit/' + $file.Name; Ok = $ok; Detail = $detail }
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
    exit 0
}
Write-Host ("{0} of {1} checks failed." -f $failed, $results.Count) -ForegroundColor Red
exit 1
