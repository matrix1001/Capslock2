# Builds a portable script zip and a standalone compiled EXE. Does not tag,
# push or publish anything.
#
# The version in lib/core/version.ahk is the single source of truth: this
# script refuses to build when -Version and AppVersion.Value disagree.
param(
[string]$Version = '3.5.1',
    [switch]$SkipTests,
    [switch]$SkipExe,
    [string]$OutDir = '',
    [string]$Ahk2ExePath = '',
    [string]$BaseExe = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

function Get-Ahk2ExePath {
    if ($script:Ahk2ExePath -ne '') {
        if (-not (Test-Path -LiteralPath $script:Ahk2ExePath)) { throw "Ahk2Exe not found: $($script:Ahk2ExePath)" }
        return (Resolve-Path -LiteralPath $script:Ahk2ExePath).Path
    }
    if ($env:AHK2EXE -and (Test-Path -LiteralPath $env:AHK2EXE)) {
        return (Resolve-Path -LiteralPath $env:AHK2EXE).Path
    }
    $helper = Join-Path $PSScriptRoot 'get-ahk2exe.ps1'
    $resolved = & $helper
    if ($LASTEXITCODE -ne 0 -or -not $resolved) { throw 'Could not prepare Ahk2Exe' }
    return [string]$resolved
}

function Get-BaseExePath {
    if ($script:BaseExe -ne '') {
        if (-not (Test-Path -LiteralPath $script:BaseExe)) { throw "AutoHotkey base EXE not found: $($script:BaseExe)" }
        return (Resolve-Path -LiteralPath $script:BaseExe).Path
    }
    if ($env:AHK_EXE -and (Test-Path -LiteralPath $env:AHK_EXE)) {
        return (Resolve-Path -LiteralPath $env:AHK_EXE).Path
    }
    $default = Join-Path $env:ProgramFiles 'AutoHotkey\v2\AutoHotkey64.exe'
    if (Test-Path -LiteralPath $default) {
        return $default
    }
    throw 'AutoHotkey v2.0.33+ (AutoHotkey64.exe) not found; pass -BaseExe or install AutoHotkey v2'
}

if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Version must look like 1.2.3" }

$versionFile = Join-Path $root 'lib\core\version.ahk'
$versionText = Get-Content $versionFile -Raw
if ($versionText -notmatch 'static\s+Value\s*:=\s*"([^"]+)"') {
    throw "Could not read AppVersion.Value from $versionFile"
}
$appVersion = $Matches[1]
if ($appVersion -ne $Version) {
    throw "AppVersion.Value is '$appVersion' but -Version is '$Version'"
}
if (Test-Path (Join-Path $root '.git')) {
    $existingTag = & git -C $root tag --list "v$Version"
    if ($existingTag) {
        throw "Tag v$Version already exists; choose a new release version instead of reusing a published one"
    }
}

if (-not $SkipTests) {
    Write-Host 'Running the complete test suite (including desktop-only checks) before packaging...'
    $runner = Join-Path $root 'tests\run-tests.ps1'
    & $runner -IncludeDesktop
    if ($LASTEXITCODE -ne 0) {
        throw "Tests failed (exit $LASTEXITCODE); release build aborted"
    }
} else {
    Write-Warning 'Skipping tests because -SkipTests was specified'
}

$stage = Join-Path $root "temp\capslock2-release-$Version"
$dist = if ($OutDir -ne '') {
    if ([IO.Path]::IsPathRooted($OutDir)) { [IO.Path]::GetFullPath($OutDir) } else { Join-Path $root $OutDir }
} else {
    Join-Path $root 'dist'
}

New-Item -ItemType Directory -Force -Path (Join-Path $root 'temp') | Out-Null
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null
New-Item -ItemType Directory -Force $dist | Out-Null

$items = @(
    'capslock2.ahk',
    'lib',
    'icon',
    'assets',
    'LICENSE',
    'README.md',
    'README-EN.md',
    'FAQ.md',
    'CHANGELOG.md',
    'docs/guide.md',
    'docs/guide-en.md',
    'docs/architecture.md',
    'Settings.ini.example'
)
foreach ($item in $items) {
    $source = Join-Path $root $item
    if (-not (Test-Path $source)) { throw "Missing release input: $item" }
    $destination = Join-Path $stage $item
    $parent = Split-Path -Path $destination -Parent
    if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    Copy-Item $source $destination -Recurse -Force
}

if (Test-Path (Join-Path $stage 'Settings.ini')) {
    throw 'Release staging directory contains a user Settings.ini'
}

$zip = Join-Path $dist "Capslock2-v$Version.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -CompressionLevel Optimal

# Inspect the archive itself, not just the staging directory: a wrong -Path or
# an accidental exclude should fail the build instead of shipping a zip that
# cannot start.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::OpenRead($zip)
try {
    $entries = @($archive.Entries | ForEach-Object { $_.FullName.Replace('\', '/') })
} finally {
    $archive.Dispose()
}
$required = @(
    'capslock2.ahk',
    'lib/core/version.ahk',
    'lib/app/app.ahk',
    'lib/ui/settings_gui.ahk',
    'lib/ui/strings.ahk',
    'lib/ui/strings_settings.ahk',
    'assets/social-preview.png',
    'assets/social-preview-en.png',
    'assets/gifs/cursor-zh.gif',
    'assets/gifs/caps-space-launcher-zh.gif',
    'assets/gifs/caps-space-launcher-en.gif',
    'assets/gifs/caps-space-ai-zh.gif',
    'assets/gifs/caps-space-ai-en.gif',
    'assets/gifs/caps-s-ai-zh.gif',
    'assets/gifs/caps-s-ai-en.gif',
    'assets/caps-hud-zh.png',
    'assets/caps-hud-en.png',
    'assets/key-help-zh.png',
    'assets/key-help-en.png',
    'docs/guide.md',
    'docs/guide-en.md',
    'FAQ.md',
    'CHANGELOG.md',
    'LICENSE',
    'Settings.ini.example'
)
foreach ($entry in $required) {
    if ($entries -notcontains $entry) {
        throw "Release zip is missing $entry"
    }
}

$zipHash = (Get-FileHash $zip -Algorithm SHA256).Hash

$exeBuilt = $false
$exe = Join-Path $dist "Capslock2-v$Version.exe"
$exeHash = ''
if (-not $SkipExe) {
    $compiler = Get-Ahk2ExePath
    $base = Get-BaseExePath
    $compileOut = Join-Path $stage 'Capslock2.exe'
    if (Test-Path -LiteralPath $compileOut) { Remove-Item -LiteralPath $compileOut -Force }
    $compileTemp = Join-Path $stage 'ahk2exe-tmp'
    if (Test-Path -LiteralPath $compileTemp) { Remove-Item -LiteralPath $compileTemp -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $compileTemp | Out-Null
    $compileScript = Join-Path $root ".capslock2-compile-$PID.ahk"
    $compileLines = @(
        ';@Ahk2Exe-SetName Capslock2'
        ";@Ahk2Exe-SetVersion $Version"
        ';@Ahk2Exe-SetDescription Capslock2'
        ';@Ahk2Exe-SetProductName Capslock2'
        ';@Ahk2Exe-SetOrigFilename Capslock2.exe'
        '#Include "capslock2.ahk"'
    )
    [IO.File]::WriteAllText($compileScript, ($compileLines -join "`n") + "`n", [Text.UTF8Encoding]::new($false))

    $previousTemp = $env:TEMP
    $previousTmp = $env:TMP
    try {
        # Ahk2Exe stages its output in %TEMP%; keep that inside the build
        # directory so a locked-down or redirected user temp can't block it.
        $env:TEMP = $compileTemp
        $env:TMP = $compileTemp
        $compileArgs = @(
            '/in', ('"' + $compileScript + '"'),
            '/out', ('"' + $compileOut + '"'),
            '/base', ('"' + $base + '"'),
            '/icon', ('"' + (Join-Path $root 'icon\capslock2.ico') + '"'),
            '/compress', '0',
            '/silent'
        )
        # Windows PowerShell 5.1 can lose the Process object while -PassThru
        # is waiting on a short-lived GUI compiler. Use the .NET API directly
        # so the compiler has fully exited (and released its inputs) before
        # reading ExitCode or touching the output.
        $compileInfo = New-Object System.Diagnostics.ProcessStartInfo
        $compileInfo.FileName = $compiler
        $compileInfo.Arguments = ($compileArgs -join ' ')
        $compileInfo.WorkingDirectory = $root
        $compileInfo.UseShellExecute = $false
        $compileInfo.CreateNoWindow = $true
        $compileProcess = [System.Diagnostics.Process]::Start($compileInfo)
        if (-not $compileProcess.WaitForExit(300000)) {
            try { $compileProcess.Kill() } catch {}
            throw 'Ahk2Exe timed out after 300 seconds'
        }
        $compileExitCode = $compileProcess.ExitCode
    } finally {
        $env:TEMP = $previousTemp
        $env:TMP = $previousTmp
        if (Test-Path -LiteralPath $compileScript) { Remove-Item -LiteralPath $compileScript -Force }
    }
    if ($compileExitCode -ne 0 -or -not (Test-Path -LiteralPath $compileOut)) {
        throw "Ahk2Exe failed (exit $compileExitCode)"
    }
    $header = [IO.File]::ReadAllBytes($compileOut)[0..1]
    if ($header[0] -ne 0x4D -or $header[1] -ne 0x5A) {
        throw 'Compiled output is not a PE file'
    }
    $compiledVersion = (Get-Item -LiteralPath $compileOut).VersionInfo.ProductVersion
    if ($compiledVersion -notlike "$Version*") {
        throw "Compiled EXE version mismatch: $compiledVersion"
    }
    Copy-Item -LiteralPath $compileOut -Destination $exe -Force
    $exeHash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
    $exeBuilt = $true
} else {
    Write-Warning 'Skipping the compiled EXE because -SkipExe was specified'
}

$sumLines = @("$zipHash  Capslock2-v$Version.zip")
if ($exeBuilt) {
    $sumLines += "$exeHash  Capslock2-v$Version.exe"
}
$sumsPath = Join-Path $dist 'SHA256SUMS.txt'
Set-Content -Path $sumsPath -Value ($sumLines -join "`n") -Encoding ascii -NoNewline

Write-Host "Built   $zip"
Write-Host "SHA256  $zipHash"
if ($exeBuilt) {
    Write-Host "Built   $exe"
    Write-Host "SHA256  $exeHash"
}
Write-Host "Version $appVersion"
Write-Host "Sums    $sumsPath"
Write-Host ''
Write-Host 'Not published. Tag/push/release only when explicitly requested.'
