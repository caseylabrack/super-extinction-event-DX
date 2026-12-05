# Packages Super Extinction Event into:
#   1. dist\SuperExtinctionEvent.love       (cross-platform LOVE archive)
#   2. dist\SuperExtinctionEvent\           (standalone fused Windows .exe + DLLs)
#   3. dist\SuperExtinctionEvent-win64.zip  (ready-to-share Windows zip)
param(
    [string]$LoveDir = (Join-Path $PSScriptRoot "..\love-11.5-win64"),
    [string]$AppName = "SuperExtinctionEvent",
    [string]$OutDir  = (Join-Path $PSScriptRoot "dist")
)

$ErrorActionPreference = "Stop"

$ProjectDir = $PSScriptRoot
$LoveDir = (Resolve-Path $LoveDir).Path
$LoveExe = Join-Path $LoveDir "love.exe"

if (-not (Test-Path $LoveExe)) {
    throw "Could not find love.exe at '$LoveExe'. Pass -LoveDir <path> to locate LOVE 11.5."
}

$DistDir    = $OutDir
$StageDir   = Join-Path $DistDir "_stage"
$LoveFile   = Join-Path $DistDir "$AppName.love"
$WinDir     = Join-Path $DistDir $AppName
$WinExe     = Join-Path $WinDir "$AppName.exe"
$WinZip     = Join-Path $DistDir "$AppName-win64.zip"

# Clean previous build outputs
if (Test-Path $DistDir) { Remove-Item $DistDir -Recurse -Force }
New-Item -ItemType Directory -Path $StageDir, $WinDir | Out-Null

# Collect game files (excluding dev/git/build metadata and dev-only overlays)
$ExcludeNames = @(
    ".git", ".vscode", "dist",
    ".gitignore", ".luarc.json", "build.ps1",
    "glow_dev_ui.lua", "perf_hud.lua", "build_config.lua"
)

Get-ChildItem -Path $ProjectDir -Force | Where-Object {
    ($ExcludeNames -notcontains $_.Name) -and ($_.Extension -ne ".love")
} | ForEach-Object {
    Copy-Item -Path $_.FullName -Destination $StageDir -Recurse -Force
}

# Generate release build configuration (disables performance & glow dev controls)
$BuildConfigPath = Join-Path $StageDir "build_config.lua"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($BuildConfigPath, "return { release = true }`n", $Utf8NoBom)

# 1. Create .love archive (main.lua at archive root)
$TempZip = Join-Path $DistDir "$AppName.zip"
Compress-Archive -Path (Join-Path $StageDir "*") -DestinationPath $TempZip -CompressionLevel Optimal
Move-Item -Path $TempZip -Destination $LoveFile -Force
Remove-Item -Path $StageDir -Recurse -Force

# 2. Fuse love.exe + .love into standalone Windows .exe
$ExeBytes  = [System.IO.File]::ReadAllBytes($LoveExe)
$LoveBytes = [System.IO.File]::ReadAllBytes($LoveFile)
$OutStream = [System.IO.File]::Create($WinExe)
try {
    $OutStream.Write($ExeBytes, 0, $ExeBytes.Length)
    $OutStream.Write($LoveBytes, 0, $LoveBytes.Length)
} finally {
    $OutStream.Dispose()
}

# Copy LOVE runtime DLLs and license
Get-ChildItem -Path $LoveDir -Filter "*.dll" | ForEach-Object {
    Copy-Item -Path $_.FullName -Destination $WinDir -Force
}
$LicensePath = Join-Path $LoveDir "license.txt"
if (Test-Path $LicensePath) {
    Copy-Item -Path $LicensePath -Destination $WinDir -Force
}

# 3. Create distributable Windows zip
Compress-Archive -Path $WinDir -DestinationPath $WinZip -CompressionLevel Optimal

Write-Host ""
Write-Host "Build complete! (release mode: perf & glow controls disabled)" -ForegroundColor Green
Write-Host "  .love archive : $LoveFile"
Write-Host "  Windows folder: $WinDir"
Write-Host "  Windows zip   : $WinZip"
