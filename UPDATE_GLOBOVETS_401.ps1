# GLOBOVETS 4.0.0 TO 4.0.1 IN-PLACE UPDATER
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host ""
Write-Host "=== GLOBOVETS 4.0.0 TO 4.0.1 IN-PLACE UPDATE ===" -ForegroundColor Cyan
$root = [System.IO.Path]::GetFullPath((Get-Location).Path)
$packagePath = Join-Path $root "package.json"
$dbPath = Join-Path $root "data\globovets.sqlite"
$envPath = Join-Path $root ".env"

if (-not (Test-Path -LiteralPath $packagePath)) { throw "package.json was not found. Run from the existing Globovets folder." }
if (-not (Test-Path -LiteralPath $dbPath)) { throw "data\globovets.sqlite was not found. Nothing was changed." }
if (-not (Test-Path -LiteralPath $envPath)) { throw ".env was not found. Nothing was changed." }

$installed = Get-Content -LiteralPath $packagePath -Raw | ConvertFrom-Json
if ($installed.version -eq "4.0.1") { Write-Host "Already version 4.0.1." -ForegroundColor Green; exit 0 }
if ($installed.version -ne "4.0.0") { throw "Expected version 4.0.0, found $($installed.version). Nothing was changed." }
foreach ($file in @("index.js","legacy.js")) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $file))) { throw "$file is missing. Nothing was changed." }
}

Write-Host "Installation: $root"
Write-Host "SQLite and .env found. They will be preserved."
$answer = Read-Host "Stop the bot completely, then type Y to continue"
if ($answer -notmatch "^(Y|y)$") { throw "Cancelled. No files were changed." }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$parent = Split-Path -Path $root -Parent
$backup = Join-Path $parent ("globovets-40-backup-" + $stamp)
$temp = Join-Path $env:TEMP ("globovets401-" + $stamp)
$zip = Join-Path $temp "source.zip"
$extract = Join-Path $temp "source"
$files = @("index.js","legacy.js","package.json","package-lock.json","README.md")
$source = Join-Path $extract "prodivan-shop-main\Globovec 4.0.1"

try {
    New-Item -ItemType Directory -Path $backup -Force | Out-Null
    New-Item -ItemType Directory -Path $temp -Force | Out-Null

    Write-Host "Downloading the GitHub project archive..."
    $archiveUrl = "https://codeload.github.com/sourand365/prodivan-shop/zip/refs/heads/main"
    Invoke-WebRequest -UseBasicParsing -Uri $archiveUrl -OutFile $zip
    if (-not (Test-Path -LiteralPath $zip) -or (Get-Item -LiteralPath $zip).Length -lt 100000) {
        throw "GitHub archive download failed or returned an unexpectedly small file."
    }

    Write-Host "Extracting update files..."
    Expand-Archive -LiteralPath $zip -DestinationPath $extract -Force
    if (-not (Test-Path -LiteralPath $source)) { throw "Folder Globovec 4.0.1 was not found inside the GitHub archive." }

    foreach ($file in $files) {
        $candidate = Join-Path $source $file
        if (-not (Test-Path -LiteralPath $candidate)) { throw "Update archive is missing $file." }
    }

    $newPackage = Get-Content -LiteralPath (Join-Path $source "package.json") -Raw | ConvertFrom-Json
    if ($newPackage.version -ne "4.0.1") { throw "Downloaded package is not version 4.0.1." }
    if ((Get-Item -LiteralPath (Join-Path $source "legacy.js")).Length -lt 100000) { throw "Downloaded legacy.js failed validation." }
    if ((Get-Item -LiteralPath (Join-Path $source "package-lock.json")).Length -lt 10000) { throw "Downloaded package-lock.json failed validation." }

    Write-Host "Creating backup of current installation (excluding node_modules)..."
    Get-ChildItem -LiteralPath $root -Force | Where-Object { $_.Name -ne "node_modules" } | Copy-Item -Destination $backup -Recurse -Force

    Write-Host "Replacing program files only. Database and .env are not touched..."
    foreach ($file in $files) {
        Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $root $file) -Force
    }

    Push-Location $root
    try {
        Write-Host "Installing dependencies..."
        & npm install --no-audit --no-fund
        if ($LASTEXITCODE -ne 0) { throw "npm install failed." }
        Write-Host "Checking JavaScript syntax..."
        & npm run check
        if ($LASTEXITCODE -ne 0) { throw "npm run check failed." }
    } finally { Pop-Location }

    if (-not (Test-Path -LiteralPath $dbPath)) { throw "SQLite database is missing after update." }
    if (-not (Test-Path -LiteralPath $envPath)) { throw ".env is missing after update." }

    Write-Host ""
    Write-Host "UPDATE COMPLETED: GLOBOVETS 4.0.1" -ForegroundColor Green
    Write-Host "Backup: $backup"
    Write-Host "SQLite database and .env were preserved."
    Write-Host "Start the bot with npm start."
}
catch {
    Write-Host ""
    Write-Host ("UPDATE FAILED: " + $_.Exception.Message) -ForegroundColor Red
    if (Test-Path -LiteralPath $backup) {
        Write-Host "Restoring program files from backup..."
        foreach ($file in $files) {
            $old = Join-Path $backup $file
            if (Test-Path -LiteralPath $old) { Copy-Item -LiteralPath $old -Destination (Join-Path $root $file) -Force }
        }
        Write-Host ("Backup folder: " + $backup)
    }
    throw
}
finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
}
