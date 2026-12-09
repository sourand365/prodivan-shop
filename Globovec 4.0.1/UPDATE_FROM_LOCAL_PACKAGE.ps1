# GLOBOVETS 4.0.0 TO 4.0.1 LOCAL PACKAGE UPDATER
$ErrorActionPreference = "Stop"
$source = [System.IO.Path]::GetFullPath($PSScriptRoot)
Write-Host ""
Write-Host "=== GLOBOVETS 4.0.0 TO 4.0.1 LOCAL UPDATE ===" -ForegroundColor Cyan

$sourcePackagePath = Join-Path $source "package.json"
$files = @("index.js", "legacy.js", "package.json", "package-lock.json", "README.md")
foreach ($file in $files) {
    if (-not (Test-Path -LiteralPath (Join-Path $source $file))) {
        throw "Source package is incomplete: $file is missing."
    }
}
$sourcePackage = Get-Content -LiteralPath $sourcePackagePath -Raw | ConvertFrom-Json
if ($sourcePackage.version -ne "4.0.1") { throw "The downloaded package is not version 4.0.1." }

$rootInput = Read-Host "Paste the FULL path to your existing Globovets 4.0.0 folder"
if ([string]::IsNullOrWhiteSpace($rootInput)) { throw "No installation path provided." }
$root = [System.IO.Path]::GetFullPath($rootInput.Trim('"'))
$packagePath = Join-Path $root "package.json"
$dbPath = Join-Path $root "data\globovets.sqlite"
$envPath = Join-Path $root ".env"

if (-not (Test-Path -LiteralPath $packagePath)) { throw "package.json was not found in the selected folder." }
if (-not (Test-Path -LiteralPath $dbPath)) { throw "data\globovets.sqlite was not found. Nothing was changed." }
if (-not (Test-Path -LiteralPath $envPath)) { throw ".env was not found. Nothing was changed." }
$installed = Get-Content -LiteralPath $packagePath -Raw | ConvertFrom-Json
if ($installed.version -eq "4.0.1") { Write-Host "Already updated to 4.0.1." -ForegroundColor Green; exit 0 }
if ($installed.version -ne "4.0.0") { throw "Expected installed version 4.0.0, found $($installed.version). Nothing was changed." }

Write-Host "Target: $root"
Write-Host "SQLite database and .env detected."
$answer = Read-Host "Stop the bot completely, then type Y to continue"
if ($answer -notmatch "^(Y|y)$") { throw "Cancelled. No files were changed." }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backup = Join-Path (Split-Path $root -Parent) ("globovets-40-backup-" + $stamp)
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$tempBackup = Join-Path $backup "_program_files"
New-Item -ItemType Directory -Path $tempBackup -Force | Out-Null
foreach ($file in $files) {
    $old = Join-Path $root $file
    if (Test-Path -LiteralPath $old) { Copy-Item -LiteralPath $old -Destination $tempBackup -Force }
}
try {
    Write-Host "Installing local 4.0.1 package. Database and .env will not be copied or overwritten..."
    foreach ($file in $files) {
        Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $root $file) -Force
    }
    Push-Location $root
    try {
        & npm install --no-audit --no-fund
        if ($LASTEXITCODE -ne 0) { throw "npm install failed." }
        & npm run check
        if ($LASTEXITCODE -ne 0) { throw "npm run check failed." }
    } finally { Pop-Location }
    if (-not (Test-Path -LiteralPath $dbPath)) { throw "SQLite database missing after update." }
    if (-not (Test-Path -LiteralPath $envPath)) { throw ".env missing after update." }
    Write-Host ""
    Write-Host "UPDATE COMPLETED: GLOBOVETS 4.0.1" -ForegroundColor Green
    Write-Host "Backup: $backup"
    Write-Host "Database and .env preserved."
} catch {
    Write-Host "UPDATE FAILED: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Restoring original program files..."
    foreach ($file in $files) {
        $old = Join-Path $tempBackup $file
        if (Test-Path -LiteralPath $old) { Copy-Item -LiteralPath $old -Destination (Join-Path $root $file) -Force }
    }
    throw
}
