# Builds a portable release zip. Does not tag, push or publish anything.
#
# The version in lib/core/version.ahk is the single source of truth: this
# script refuses to build when -Version and AppVersion.Value disagree.
param(
[string]$Version = '3.2.0',
    [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$stage = Join-Path $env:TEMP "capslock2-release-$Version"
$dist = Join-Path $root 'dist'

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

if (-not $SkipTests) {
    Write-Host 'Running the full test suite before packaging...'
    $runner = Join-Path $root 'tests\run-tests.ps1'
    & $runner
    if ($LASTEXITCODE -ne 0) {
        throw "Tests failed (exit $LASTEXITCODE); release build aborted"
    }
} else {
    Write-Warning 'Skipping tests because -SkipTests was specified'
}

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
    'assets/gifs/cursor-zh.gif',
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

$hash = (Get-FileHash $zip -Algorithm SHA256).Hash
$sums = "$hash  Capslock2-v$Version.zip`n"
Set-Content -Path (Join-Path $dist 'SHA256SUMS.txt') -Value $sums -Encoding ascii -NoNewline

Write-Host "Built   $zip"
Write-Host "Version $appVersion"
Write-Host "SHA256  $hash"
Write-Host "Sums    $(Join-Path $dist 'SHA256SUMS.txt')"
Write-Host ''
Write-Host 'Not published. Tag/push/release only when explicitly requested.'
