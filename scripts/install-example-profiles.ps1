[CmdletBinding()]
param(
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$sourceProfiles = Join-Path $repoRoot "profiles"
$targetProfiles = Join-Path $env:USERPROFILE ".codex\profiles"

if (-not (Test-Path $targetProfiles)) {
    New-Item -ItemType Directory -Force $targetProfiles | Out-Null
}

$copied = @()
$skipped = @()

foreach ($profileDir in Get-ChildItem -Path $sourceProfiles -Directory) {
    $targetDir = Join-Path $targetProfiles $profileDir.Name
    if ((Test-Path $targetDir) -and (-not $Force)) {
        $skipped += $profileDir.Name
        continue
    }

    if (Test-Path $targetDir) {
        Remove-Item -Recurse -Force $targetDir
    }

    Copy-Item -Recurse -Force $profileDir.FullName $targetDir
    $copied += $profileDir.Name
}

if ($copied.Count -gt 0) {
    Write-Host ("Installed profiles: {0}" -f ($copied -join ", ")) -ForegroundColor Green
}

if ($skipped.Count -gt 0) {
    Write-Host ("Skipped existing profiles: {0}" -f ($skipped -join ", ")) -ForegroundColor Yellow
    Write-Host "Run with -Force to overwrite existing example profiles."
}
