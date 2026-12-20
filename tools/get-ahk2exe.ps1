# Ensures the pinned official Ahk2Exe compiler is available under .tools/ahk2exe.
# Writes the path of Ahk2Exe.exe to stdout. Never installs anything system-wide.
param(
    [string]$Destination = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $Destination) { $Destination = Join-Path $root '.tools\ahk2exe' }
$compiler = Join-Path $Destination 'Ahk2Exe.exe'
if (Test-Path -LiteralPath $compiler) {
    Write-Output $compiler
    exit 0
}

$version = '1.1.37.02a2'
$zipName = "Ahk2Exe$version.zip"
$url = "https://github.com/AutoHotkey/Ahk2Exe/releases/download/Ahk2Exe$version/$zipName"
$expectedSha256 = 'c29b8c3a5124850d79fc9e66e2ca79677c377d7f31631ad3022ba159c5d9e3be'
New-Item -ItemType Directory -Force -Path $Destination | Out-Null
$zipPath = Join-Path $Destination $zipName
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
Write-Host 'Downloading Ahk2Exe ...'
$downloaded = $false
if (Get-Command gh -ErrorAction SilentlyContinue) {
    & gh release download "Ahk2Exe$version" --repo 'AutoHotkey/Ahk2Exe' --pattern $zipName --dir $Destination --clobber
    if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $zipPath)) {
        $downloaded = $true
    }
}
if (-not $downloaded) {
    $previousProgress = $ProgressPreference
    $ProgressPreference = 'SilentlyContinue'
    try {
        try {
            Invoke-WebRequest -Uri $url -OutFile $zipPath -UseBasicParsing
            $downloaded = $true
        } catch {
            $downloadError = $_.Exception.Message
        }
    } finally {
        $ProgressPreference = $previousProgress
    }
}
if (-not $downloaded) {
    throw "Could not download Ahk2Exe ($downloadError); sign in with GitHub CLI (gh auth login), or pass -Ahk2ExePath / set AHK2EXE to an existing compiler."
}
$actual = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actual -ne $expectedSha256) {
    Remove-Item -LiteralPath $zipPath -Force
    throw "Ahk2Exe download checksum mismatch: $actual"
}
$extract = Join-Path $Destination 'extract'
if (Test-Path -LiteralPath $extract) { Remove-Item -LiteralPath $extract -Recurse -Force }
Expand-Archive -LiteralPath $zipPath -DestinationPath $extract -Force
$found = Get-ChildItem -LiteralPath $extract -Recurse -Filter 'Ahk2Exe.exe' -File | Select-Object -First 1
if (-not $found) { throw 'Ahk2Exe.exe missing from the downloaded archive' }
Move-Item -LiteralPath $found.FullName -Destination $compiler -Force
Remove-Item -LiteralPath $extract -Recurse -Force
Remove-Item -LiteralPath $zipPath -Force
Write-Output $compiler
