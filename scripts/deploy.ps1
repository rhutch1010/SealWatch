<#
.SYNOPSIS
    Deploys SealWatch to your local World of Warcraft: Forever AddOns folder,
    or builds a clean .zip package for manual CurseForge upload.

.EXAMPLE
    .\scripts\deploy.ps1
    Copies SealWatch to D:\World of Warcraft\_forever_\Interface\AddOns\SealWatch

.EXAMPLE
    .\scripts\deploy.ps1 -Zip -Version 1.0.0
    Creates dist\SealWatch-1.0.0.zip ready for manual upload.
#>
param(
    [string]$WowRoot = "D:\World of Warcraft",
    [string]$Flavor = "_forever_",
    [switch]$Zip,
    [string]$Version = "dev",
    [switch]$NoPause
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$AddonFiles = @(
    "SealWatch.toc",
    "Locales\Base.lua",
    "Data.lua",
    "UI.lua",
    "Minimap.lua",
    "Options.lua",
    "Core.lua",
    "LICENSE"
)

function Copy-AddonFiles {
    param([string]$Destination)

    if (-not (Test-Path $Destination)) {
        New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    }

    foreach ($file in $AddonFiles) {
        $src = Join-Path $RepoRoot $file
        if (-not (Test-Path $src)) {
            throw "Missing required addon file: $src"
        }
        $dst = Join-Path $Destination $file
        $dstDir = Split-Path -Parent $dst
        if (-not (Test-Path $dstDir)) {
            New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
        }
        if ($file -eq "SealWatch.toc" -and $Version -ne "") {
            $content = Get-Content -Path $src -Raw
            $content = $content.Replace("@project-version@", $Version)
            # Write UTF-8 without BOM so WoW parses line 1 (## Interface) properly
            $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
            [System.IO.File]::WriteAllText($dst, $content, $utf8NoBom)
        } else {
            Copy-Item -Path $src -Destination $dst -Force
        }
    }
}

$exitCode = 0

try {
    if ($Zip) {
        $distDir = Join-Path $RepoRoot "dist"
        $stageRoot = Join-Path $distDir "stage"
        $stageAddon = Join-Path $stageRoot "SealWatch"
        $zipPath = Join-Path $distDir ("SealWatch-" + $Version + ".zip")

        if (Test-Path $stageRoot) { Remove-Item $stageRoot -Recurse -Force }
        if (Test-Path $zipPath) { Remove-Item $zipPath -Force }

        Copy-AddonFiles -Destination $stageAddon
        Compress-Archive -Path $stageAddon -DestinationPath $zipPath -Force
        Remove-Item $stageRoot -Recurse -Force

        Write-Host "Built package: $zipPath" -ForegroundColor Green
    } else {
        Write-Host "=== SealWatch Deploy ===" -ForegroundColor Magenta
        Write-Host "Source: $RepoRoot"

        if (-not (Test-Path $WowRoot)) {
            throw "WoW folder not found at '$WowRoot'. Check your WoW install path."
        }

        $flavorDir = Join-Path $WowRoot $Flavor
        if (-not (Test-Path $flavorDir)) {
            $found = (Get-ChildItem -Path $WowRoot -Directory | Select-Object -ExpandProperty Name) -join ", "
            throw "Game flavor folder '$flavorDir' was NOT found! Folders found inside '$WowRoot': $found"
        }

        $targetDir = Join-Path $flavorDir "Interface\AddOns\SealWatch"
        Copy-AddonFiles -Destination $targetDir

        Write-Host ""
        Write-Host "SUCCESS! Deployed SealWatch ($Version) to:" -ForegroundColor Green
        Write-Host "  $targetDir" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Installed files:" -ForegroundColor White
        Get-ChildItem -Path $targetDir -File | Format-Table Name, Length, LastWriteTime -AutoSize | Out-String | Write-Host
        Write-Host "Next step:" -ForegroundColor Yellow
        Write-Host "  - First time installing: FULLY exit and relaunch WoW: Forever, then check 'SealWatch' in AddOns."
        Write-Host "  - Subsequent updates: type /reload in-game."
        Write-Host "  - In-game commands: /seal, /seal unlock, /seal test, or click the Minimap button."
    }
} catch {
    $exitCode = 1
    Write-Host ""
    Write-Host "DEPLOY FAILED:" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
}

if (-not $Zip -and -not $NoPause) {
    Write-Host ""
    Read-Host "Press Enter to close this window" | Out-Null
}

exit $exitCode
