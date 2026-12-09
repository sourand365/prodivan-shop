# GLOBOVETS 4.0.0 TO 4.0.1 IN-PLACE UPDATER
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host ""
Write-Host "=== GLOBOVETS 4.0.0 TO 4.0.1 IN-PLACE UPDATE ===" -ForegroundColor Cyan
$root = [System.IO.Path]::GetFullPath((Get-Location).Path)
$packagePath = Join-Path $root "package.json"
$dbPath = Join-Path $root "data\globovets.sqlite"
$envPath = Join-Path $root ".env"

if (-not (Test-Path -LiteralPath $packagePath)) { throw "package.json was not found. Run this updater from the existing Globovets 4.0.0 folder." }
if (-not (Test-Path -LiteralPath $dbPath)) { throw "data\globovets.sqlite was not found. Nothing was changed." }
if (-not (Test-Path -LiteralPath $envPath)) { throw ".env was not found. Nothing was changed." }

$package = Get-Content -LiteralPath $packagePath -Raw | ConvertFrom-Json
if ($package.version -eq "4.0.1") {
    Write-Host "This installation is already version 4.0.1." -ForegroundColor Green
    exit 0
}
if ($package.version -ne "4.0.0") {
    throw ("Expected version 4.0.0, found " + $package.version + ". Nothing was changed.")
}
if (-not (Test-Path (Join-Path $root "legacy.js")) -or -not (Test-Path (Join-Path $root "index.js"))) {
    throw "index.js or legacy.js is missing. Nothing was changed."
}

Write-Host ("Target folder: " + $root)
Write-Host "SQLite database and .env found."
Write-Host "IMPORTANT: Stop the bot before continuing."
$answer = Read-Host "Is the bot stopped? Type Y to continue"
if ($answer -notmatch "^(Y|y)$") { throw "Cancelled. No files were changed." }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$parent = Split-Path -Path $root -Parent
$backup = Join-Path $parent ("globovets-40-backup-" + $stamp)
$temp = Join-Path $env:TEMP ("globovets401-" + $stamp)
New-Item -ItemType Directory -Path $backup -Force | Out-Null
New-Item -ItemType Directory -Path $temp -Force | Out-Null
$files = @("index.js", "legacy.js", "package.json", "package-lock.json", "README.md")
$base = "https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovec%204.0.1/"

try {
    Write-Host "Creating full backup (except node_modules)..."
    Get-ChildItem -LiteralPath $root -Force | Where-Object { $_.Name -ne "node_modules" } | Copy-Item -Destination $backup -Recurse -Force

    foreach ($file in $files) {
        Write-Host ("Downloading " + $file + "...")
        $target = Join-Path $temp $file
        Invoke-WebRequest -UseBasicParsing -Uri ($base + [Uri]::EscapeDataString($file)) -OutFile $target
        if (-not (Test-Path -LiteralPath $target) -or (Get-Item -LiteralPath $target).Length -lt 20) {
            throw ("Download failed or file is too small: " + $file)
        }
    }

    $newPackage = Get-Content -LiteralPath (Join-Path $temp "package.json") -Raw | ConvertFrom-Json
    if ($newPackage.version -ne "4.0.1") { throw "Downloaded package is not version 4.0.1." }
    if ((Get-Item -LiteralPath (Join-Path $temp "legacy.js")).Length -lt 100000) { throw "Downloaded legacy.js failed validation." }
    if ((Get-Item -LiteralPath (Join-Path $temp "package-lock.json")).Length -lt 10000) { throw "Downloaded package-lock.json failed validation." }

    Write-Host "Replacing program files only. .env and data are not touched..."
    foreach ($file in $files) {
        Copy-Item -LiteralPath (Join-Path $temp $file) -Destination (Join-Path $root $file) -Force
    }

    Push-Location $root
    try {
        Write-Host "Installing dependencies..."
        & npm install --no-audit --no-fund
        if ($LASTEXITCODE -ne 0) { throw "npm install failed." }

        Write-Host "Checking JavaScript syntax..."
        & npm run check
        if ($LASTEXITCODE -ne 0) { throw "npm run check failed." }
    }
    finally {
        Pop-Location
    }

    if (-not (Test-Path -LiteralPath $dbPath)) { throw "SQLite database is missing after update." }
    if (-not (Test-Path -LiteralPath $envPath)) { throw ".env is missing after update." }

    Write-Host ""
    Write-Host "UPDATE COMPLETED: GLOBOVETS 4.0.1" -ForegroundColor Green
    Write-Host ("Backup: " + $backup)
    Write-Host "SQLite database and .env were preserved."
    Write-Host "Start the bot from this folder using npm start."
}
catch {
    Write-Host ""
    Write-Host ("UPDATE FAILED: " + $_.Exception.Message) -ForegroundColor Red
    Write-Host "Restoring program files from the pre-update backup..."
    foreach ($file in $files) {
        $source = Join-Path $backup $file
        if (Test-Path -LiteralPath $source) {
            Copy-Item -LiteralPath $source -Destination (Join-Path $root $file) -Force
        }
    }
    Write-Host ("Backup folder: " + $backup)
    throw
}
finally {
    if (Test-Path -LiteralPath $temp) {
        Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
