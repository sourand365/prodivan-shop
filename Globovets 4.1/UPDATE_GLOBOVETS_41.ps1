# GLOBOVETS 4.1 IN-PLACE UPDATER
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$marker = "GLOBOVETS 4.1 IN-PLACE UPDATER"
Write-Host ""
Write-Host "=== GLOBOVETS 4.1 IN-PLACE UPDATE ===" -ForegroundColor Cyan

$root = [System.IO.Path]::GetFullPath((Get-Location).Path)
$packagePath = Join-Path $root "package.json"
$envPath = Join-Path $root ".env"
$dbPath = Join-Path $root "data\globovets.sqlite"

if (-not (Test-Path -LiteralPath $packagePath)) { throw "package.json not found. Run this file from the existing Globovets installation folder." }
if (-not (Test-Path -LiteralPath $envPath)) { throw ".env not found. Nothing was changed." }
if (-not (Test-Path -LiteralPath $dbPath)) { throw "data\globovets.sqlite not found. Nothing was changed." }

$nodeVersionText = (& node.exe --version 2>$null)
if ($LASTEXITCODE -ne 0 -or $nodeVersionText -notmatch '^v?(\d+)\.') { throw "Could not determine Node.js version." }
$nodeMajor = [int]$Matches[1]
if ($nodeMajor -lt 20) { throw ("Node.js 20 or newer is required. Current: " + $nodeVersionText) }

$installed = Get-Content -LiteralPath $packagePath -Raw | ConvertFrom-Json
if ([string]$installed.version -notin @("4.0.1", "4.1.0")) {
    throw ("Unsupported installed version: " + [string]$installed.version + ". Expected 4.0.1 or 4.1.0.")
}

Write-Host ("Target folder: " + $root)
Write-Host "Existing .env and SQLite database found."
Write-Host "Stop the bot before continuing."
$answer = Read-Host "Type Y only after the bot has been stopped"
if ($answer -cne "Y") { throw "Cancelled. No files were changed." }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$parent = Split-Path -Path $root -Parent
$leaf = Split-Path -Path $root -Leaf
$backup = Join-Path $parent ($leaf + ".backup-41-" + $stamp)
$temp = Join-Path $env:TEMP ("globovets41-" + [guid]::NewGuid().ToString("N"))
$zip = Join-Path $temp "source.zip"
$extract = Join-Path $temp "source"
$source = Join-Path $extract "prodivan-shop-main\Globovets 4.1"
$backupReady = $false
$changed = $false

function Copy-InstallTree {
    param([string]$From, [string]$To, [bool]$SkipRuntime)
    New-Item -ItemType Directory -Path $To -Force | Out-Null
    Get-ChildItem -LiteralPath $From -Force | ForEach-Object {
        if ($SkipRuntime -and $_.Name -in @("node_modules", ".git")) { return }
        $dest = Join-Path $To $_.Name
        Copy-Item -LiteralPath $_.FullName -Destination $dest -Recurse -Force
    }
}

try {
    New-Item -ItemType Directory -Path $temp -Force | Out-Null

    Write-Host "Downloading the GitHub source archive..."
    Invoke-WebRequest -UseBasicParsing -Uri "https://codeload.github.com/sourand365/prodivan-shop/zip/refs/heads/main" -OutFile $zip
    if (-not (Test-Path -LiteralPath $zip) -or (Get-Item -LiteralPath $zip).Length -lt 10000) {
        throw "GitHub archive download is missing or too small."
    }

    Expand-Archive -LiteralPath $zip -DestinationPath $extract -Force
    foreach ($required in @("index.js", "legacy.js", "package.json", "package-lock.json", "assets\card_my_day.webp", "assets\card_my_week.webp", "assets\card_my_month.webp")) {
        if (-not (Test-Path -LiteralPath (Join-Path $source $required))) {
            throw ("Source validation failed. Missing: " + $required)
        }
    }

    $targetPackage = Get-Content -LiteralPath (Join-Path $source "package.json") -Raw | ConvertFrom-Json
    if ([string]$targetPackage.version -ne "4.1.0") {
        throw ("GitHub source is not marked as 4.1.0. Found: " + [string]$targetPackage.version + ". Nothing was changed.")
    }

    foreach ($card in @("card_my_day.webp", "card_my_week.webp", "card_my_month.webp")) { if ((Get-Item -LiteralPath (Join-Path $source ("assets\" + $card))).Length -lt 10000) { throw ("Card asset failed validation: " + $card) } }

    $sourceLegacy = Get-Item -LiteralPath (Join-Path $source "legacy.js")
    if ($sourceLegacy.Length -lt 100000) { throw "Source legacy.js failed size validation." }

    Write-Host "Creating a full backup (excluding node_modules)..."
    Copy-InstallTree -From $root -To $backup -SkipRuntime $true
    if (-not (Test-Path -LiteralPath (Join-Path $backup ".env")) -or -not (Test-Path -LiteralPath (Join-Path $backup "data\globovets.sqlite"))) {
        throw "Backup validation failed. The original installation has not been changed."
    }
    if ((Get-Item -LiteralPath (Join-Path $backup "data\globovets.sqlite")).Length -le 0) {
        throw "Backup database is empty. The original installation has not been changed."
    }
    $backupReady = $true

    Write-Host "Applying 4.1 files. Keeping .env and data unchanged..."
    $changed = $true
    Get-ChildItem -LiteralPath $source -Force | ForEach-Object {
        if ($_.Name -in @(".env", "data", "node_modules", "backups", ".git")) { return }
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $root $_.Name) -Recurse -Force
    }

    if (-not (Test-Path -LiteralPath $envPath)) { throw ".env disappeared during update." }
    if (-not (Test-Path -LiteralPath $dbPath)) { throw "SQLite database disappeared during update." }

    Push-Location $root
    try {
        Write-Host "Installing dependencies..."
        & npm.cmd install --no-audit --no-fund
        if ($LASTEXITCODE -ne 0) { throw "npm install failed." }

        Write-Host "Checking JavaScript syntax..."
        & npm.cmd run check
        if ($LASTEXITCODE -ne 0) { throw "npm run check failed." }
    }
    finally {
        Pop-Location
    }

    $finalPackage = Get-Content -LiteralPath $packagePath -Raw | ConvertFrom-Json
    if ([string]$finalPackage.version -ne "4.1.0") { throw "Installed package version check failed." }
    if (-not (Test-Path -LiteralPath $envPath) -or -not (Test-Path -LiteralPath $dbPath)) {
        throw "Final data preservation check failed."
    }

    Write-Host ""
    Write-Host "UPDATE COMPLETED SUCCESSFULLY." -ForegroundColor Green
    Write-Host ("Backup: " + $backup)
    Write-Host ".env and data\globovets.sqlite were preserved."
    Write-Host "Start the bot with: npm start"
}
catch {
    Write-Host ""
    Write-Host ("UPDATE FAILED: " + $_.Exception.Message) -ForegroundColor Red

    if ($changed -and $backupReady -and (Test-Path -LiteralPath $backup)) {
        Write-Host "Restoring the previous application files..."
        Get-ChildItem -LiteralPath $root -Force | ForEach-Object {
            if ($_.Name -in @(".env", "data", "node_modules", ".git")) { return }
            Remove-Item -LiteralPath $_.FullName -Recurse -Force
        }
        Get-ChildItem -LiteralPath $backup -Force | ForEach-Object {
            if ($_.Name -in @(".env", "data")) { return }
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $root $_.Name) -Recurse -Force
        }
        Write-Host "Reinstalling dependencies from the restored package-lock..."
        Push-Location $root
        try {
            & npm.cmd install --no-audit --no-fund
            if ($LASTEXITCODE -ne 0) {
                Write-Host "WARNING: dependency rollback was not fully verified. Keep the backup and do not start the bot until dependencies are repaired." -ForegroundColor Yellow
            }
        }
        finally {
            Pop-Location
        }
        Write-Host "Previous application files restored. Database and .env were not modified."
    } elseif (-not $backupReady -and (Test-Path -LiteralPath $backup)) {
        Remove-Item -LiteralPath $backup -Recurse -Force -ErrorAction SilentlyContinue
    }
    throw
}
finally {
    if (Test-Path -LiteralPath $temp) {
        Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
