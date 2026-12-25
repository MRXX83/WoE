<#
    WoE (WoW Edit Mode) - Auto Updater for Windows (PowerShell 5.1)
    Copyright (c) 2026 palozhen. All rights reserved.
    Discord:  palozhen
    Telegram: @palozhen_0
#>

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ConfigPath = Join-Path $ScriptDir 'updater.config.json'

function Get-LocalVersion([string]$tocPath) {
    if (-not (Test-Path $tocPath)) { return $null }
    $content = Get-Content $tocPath -Raw -Encoding UTF8
    if ($content -match '##\s*Version:\s*([0-9]+\.[0-9]+(?:\.[0-9]+)?)') {
        return $Matches[1].Trim()
    }
    return $null
}

function Compare-SemVer([string]$a, [string]$b) {
    if (-not $a -or -not $b) { return 0 }
    $pa = $a.Split('.') | ForEach-Object { [int]$_ }
    $pb = $b.Split('.') | ForEach-Object { [int]$_ }
    $maxLen = [Math]::Max($pa.Count, $pb.Count)
    for ($i = 0; $i -lt $maxLen; $i++) {
        $va = if ($i -lt $pa.Count) { $pa[$i] } else { 0 }
        $vb = if ($i -lt $pb.Count) { $pb[$i] } else { 0 }
        if ($va -gt $vb) { return 1 }
        if ($va -lt $vb) { return -1 }
    }
    return 0
}

Write-Host "===============================================" -ForegroundColor Cyan
Write-Host "  WoE (WoW Edit Mode) - Addon Updater" -ForegroundColor Cyan
Write-Host "  Copyright (c) 2026 palozhen" -ForegroundColor DarkGray
Write-Host "  Discord: palozhen | Telegram: @palozhen_0" -ForegroundColor DarkGray
Write-Host "===============================================" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path $ConfigPath)) {
    Write-Host "[ERROR] updater.config.json not found in $ScriptDir" -ForegroundColor Red
    exit 1
}

$cfg = Get-Content $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json

# Determine target AddOns\WoE folder
$TargetDir = $ScriptDir
if ($cfg.addonsPath -and $cfg.addonsPath.Trim() -ne '') {
    $TargetDir = Join-Path $cfg.addonsPath.Trim() 'WoE'
}

$LocalToc = Join-Path $TargetDir 'WoE.toc'
if (-not (Test-Path $LocalToc)) {
    $LocalToc = Join-Path $ScriptDir 'WoE.toc'
}
$LocalVer = Get-LocalVersion $LocalToc
Write-Host "Installed folder : $TargetDir"
Write-Host "Local version    : $(if ($LocalVer) { $LocalVer } else { 'Unknown' })"

$SourceType = if ($cfg.sourceType) { $cfg.sourceType.Trim().ToLower() } else { 'github' }
$RemoteVer = $null
$DownloadUrl = $null
$Headers = @{ 'User-Agent' = 'WoE-Updater/1.0' }

if ($SourceType -eq 'github') {
    $repo = if ($cfg.githubRepo) { $cfg.githubRepo.Trim().Trim('/') } else { '' }
    if ($repo -eq '') {
        Write-Host ""
        Write-Host "[SETUP] Please set 'githubRepo' in updater.config.json" -ForegroundColor Yellow
        Write-Host '        Example: "githubRepo": "palozhen/WoE"' -ForegroundColor Yellow
        exit 0
    }
    $branch = if ($cfg.githubBranch -and $cfg.githubBranch.Trim() -ne '') { $cfg.githubBranch.Trim() } else { 'main' }

    # Try latest GitHub Release first
    $usedRelease = $false
    try {
        $relApi = "https://api.github.com/repos/$repo/releases/latest"
        $rel = Invoke-RestMethod -Uri $relApi -Headers $Headers -TimeoutSec 15
        if ($rel -and $rel.tag_name) {
            $RemoteVer = ($rel.tag_name -replace '^[vV]', '').Trim()
            $zipAsset = $rel.assets | Where-Object { $_.name -like '*.zip' } | Select-Object -First 1
            if ($zipAsset -and $zipAsset.browser_download_url) {
                $DownloadUrl = $zipAsset.browser_download_url
            } else {
                $DownloadUrl = $rel.zipball_url
            }
            $usedRelease = $true
            Write-Host "Source           : GitHub Release ($repo @ $RemoteVer)"
        }
    } catch {
        # No published release yet; fall back to branch
    }

    if (-not $usedRelease) {
        $rawTocUrl = "https://raw.githubusercontent.com/$repo/$branch/WoE.toc"
        try {
            $rawToc = Invoke-RestMethod -Uri $rawTocUrl -Headers $Headers -TimeoutSec 15
            if ($rawToc -match '##\s*Version:\s*([0-9]+\.[0-9]+(?:\.[0-9]+)?)') {
                $RemoteVer = $Matches[1].Trim()
            }
        } catch {
            Write-Host "[WARN] Could not read remote WoE.toc from $rawTocUrl" -ForegroundColor Yellow
        }
        $DownloadUrl = "https://github.com/$repo/archive/refs/heads/$branch.zip"
        Write-Host "Source           : GitHub Branch ($repo / $branch)"
    }
} elseif ($SourceType -eq 'url') {
    if (-not $cfg.zipUrl -or $cfg.zipUrl.Trim() -eq '') {
        Write-Host ""
        Write-Host "[SETUP] Please set 'zipUrl' in updater.config.json" -ForegroundColor Yellow
        exit 0
    }
    $DownloadUrl = $cfg.zipUrl.Trim()
    if ($cfg.versionUrl -and $cfg.versionUrl.Trim() -ne '') {
        try {
            $vText = (Invoke-RestMethod -Uri $cfg.versionUrl.Trim() -Headers $Headers -TimeoutSec 15).ToString().Trim()
            if ($vText -match '([0-9]+\.[0-9]+(?:\.[0-9]+)?)') {
                $RemoteVer = $Matches[1]
            }
        } catch {
            Write-Host "[WARN] Could not fetch versionUrl; proceeding with update check." -ForegroundColor Yellow
        }
    }
    Write-Host "Source           : Direct URL"
} else {
    Write-Host "[ERROR] Unknown sourceType '$SourceType'. Use 'github' or 'url'." -ForegroundColor Red
    exit 1
}

Write-Host "Remote version   : $(if ($RemoteVer) { $RemoteVer } else { 'Unknown' })"

if ($LocalVer -and $RemoteVer) {
    $cmp = Compare-SemVer $RemoteVer $LocalVer
    if ($cmp -le 0) {
        Write-Host ""
        Write-Host "[OK] WoE is already up to date (v$LocalVer)." -ForegroundColor Green
        exit 0
    }
}

Write-Host ""
Write-Host "Downloading update..." -ForegroundColor Cyan

$WorkDir = Join-Path $env:TEMP ("WoE_Update_" + [Guid]::NewGuid().ToString('N'))
$ZipFile = Join-Path $WorkDir 'WoE.zip'
$ExtractDir = Join-Path $WorkDir 'extract'
New-Item -ItemType Directory -Path $ExtractDir -Force | Out-Null

try {
    Invoke-WebRequest -Uri $DownloadUrl -OutFile $ZipFile -Headers $Headers -UseBasicParsing -TimeoutSec 60
    Expand-Archive -Path $ZipFile -DestinationPath $ExtractDir -Force

    # Locate the folder containing WoE.toc inside the extracted zip
    $foundToc = Get-ChildItem -Path $ExtractDir -Filter 'WoE.toc' -Recurse | Select-Object -First 1
    if (-not $foundToc) {
        throw "Downloaded ZIP does not contain WoE.toc!"
    }
    $NewAddonRoot = $foundToc.Directory.FullName

    # Backup existing addon folder safely (SavedVariables live in WTF\ and are never touched)
    if (Test-Path $TargetDir) {
        $Stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
        $BackupDir = Join-Path $env:TEMP "WoE_Backup_$Stamp"
        Copy-Item -Path $TargetDir -Destination $BackupDir -Recurse -Force
        Write-Host "Backup saved     : $BackupDir" -ForegroundColor DarkGray
    } else {
        New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
    }

    # Copy updated files over target, preserving user's updater.config.json
    Get-ChildItem -Path $NewAddonRoot -Force | ForEach-Object {
        if ($_.Name -ieq 'updater.config.json') {
            return
        }
        $dest = Join-Path $TargetDir $_.Name
        if ($_.PSIsContainer) {
            if (Test-Path $dest) { Remove-Item -Path $dest -Recurse -Force }
            Copy-Item -Path $_.FullName -Destination $dest -Recurse -Force
        } else {
            Copy-Item -Path $_.FullName -Destination $dest -Force
        }
    }

    $UpdatedVer = Get-LocalVersion (Join-Path $TargetDir 'WoE.toc')
    Write-Host ""
    Write-Host "[SUCCESS] WoE updated to v$UpdatedVer!" -ForegroundColor Green
    Write-Host "Run /reload inside WoW if the game is currently open." -ForegroundColor Yellow
} finally {
    if (Test-Path $WorkDir) {
        Remove-Item -Path $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
