# GLOBOVETS 4.0.1 GROUP SCORE NOTIFICATIONS PATCH
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host ""
Write-Host "=== GLOBOVETS 4.0.1 GROUP SCORE PATCH ===" -ForegroundColor Cyan
$root = [System.IO.Path]::GetFullPath((Get-Location).Path)
$packagePath = Join-Path $root "package.json"
$dbPath = Join-Path $root "data\globovets.sqlite"
$envPath = Join-Path $root ".env"
$legacyPath = Join-Path $root "legacy.js"

if (-not (Test-Path -LiteralPath $packagePath)) { throw "package.json was not found. Run this updater from the existing Globovets 4.0.1 folder." }
if (-not (Test-Path -LiteralPath $dbPath)) { throw "data\globovets.sqlite was not found. Nothing was changed." }
if (-not (Test-Path -LiteralPath $envPath)) { throw ".env was not found. Nothing was changed." }
if (-not (Test-Path -LiteralPath $legacyPath)) { throw "legacy.js was not found. Nothing was changed." }

$package = Get-Content -LiteralPath $packagePath -Raw | ConvertFrom-Json
if ($package.version -ne "4.0.1") { throw ("Expected version 4.0.1, found " + $package.version + ". Nothing was changed.") }

Write-Host ("Target folder: " + $root)
Write-Host "SQLite database and .env found."
Write-Host "IMPORTANT: Stop the bot before continuing."
$answer = Read-Host "Is the bot stopped? Type Y to continue"
if ($answer -notmatch "^(Y|y)$") { throw "Cancelled. No files were changed." }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$parent = Split-Path -Path $root -Parent
$backup = Join-Path $parent ("globovets-401-score-backup-" + $stamp)
$temp = Join-Path $env:TEMP ("globovets401-score-" + $stamp)
New-Item -ItemType Directory -Path $backup -Force | Out-Null
New-Item -ItemType Directory -Path $temp -Force | Out-Null
$base = "https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovec%204.0.1/"

try {
    Copy-Item -LiteralPath $legacyPath -Destination (Join-Path $backup "legacy.js") -Force
    Write-Host "Downloading patched legacy.js..."
    $download = Join-Path $temp "legacy.js"
    Invoke-WebRequest -UseBasicParsing -Uri ($base + "legacy.js") -OutFile $download
    if (-not (Test-Path -LiteralPath $download) -or (Get-Item -LiteralPath $download).Length -lt 100000) {
        throw "Downloaded legacy.js failed size validation."
    }
    $source = Get-Content -LiteralPath $download -Raw
    if (-not $source.Contains("sendMessage(chatId,message)") -or -not $source.Contains("Не найден общий чат") ) {
        throw "Downloaded legacy.js did not pass patch validation."
    }

    Copy-Item -LiteralPath $download -Destination $legacyPath -Force
    Push-Location $root
    try {
        Write-Host "Checking JavaScript syntax..."
        & npm run check
        if ($LASTEXITCODE -ne 0) { throw "npm run check failed." }
    }
    finally {
        Pop-Location
    }

    if (-not (Test-Path -LiteralPath $dbPath)) { throw "SQLite database is missing after patch." }
    if (-not (Test-Path -LiteralPath $envPath)) { throw ".env is missing after patch." }
    Write-Host ""
    Write-Host "PATCH COMPLETED: SCORE CONFIRMATIONS GO TO THE GROUP CHAT." -ForegroundColor Green
    Write-Host ("Backup: " + $backup)
    Write-Host "SQLite database and .env were not changed."
    Write-Host "Start the bot again using npm start."
}
catch {
    Write-Host ""
    Write-Host ("PATCH FAILED: " + $_.Exception.Message) -ForegroundColor Red
    if (Test-Path -LiteralPath (Join-Path $backup "legacy.js")) {
        Copy-Item -LiteralPath (Join-Path $backup "legacy.js") -Destination $legacyPath -Force
        Write-Host "Original legacy.js restored."
    }
    throw
}
finally {
    if (Test-Path -LiteralPath $temp) {
        Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
