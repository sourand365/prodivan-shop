$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host ""
Write-Host "=== UPDATE EXISTING GLOBOVETS 3.2.1 TO 4.0 ===" -ForegroundColor Cyan
$root = [System.IO.Path]::GetFullPath((Get-Location).Path)
$packagePath = Join-Path $root "package.json"
$dbPath = Join-Path $root "data\globovets.sqlite"
$envPath = Join-Path $root ".env"

if (-not (Test-Path -LiteralPath $packagePath)) { throw "This folder has no package.json. Open the existing globovets-standalone folder first." }
if (-not (Test-Path -LiteralPath $dbPath)) { throw "The existing SQLite database data\globovets.sqlite was not found. Nothing was changed." }
if (-not (Test-Path -LiteralPath $envPath)) { throw "The .env file was not found. Nothing was changed to avoid losing the bot token." }

$package = Get-Content -LiteralPath $packagePath -Raw | ConvertFrom-Json
if ($package.version -ne "3.2.1") {
    throw ("Expected the existing 3.2.1 installation, but found version " + $package.version + ". Nothing was changed.")
}
if (-not (Test-Path (Join-Path $root "legacy.js")) -or -not (Test-Path (Join-Path $root "index.js"))) {
    throw "index.js or legacy.js is missing. Nothing was changed."
}

Write-Host "Target folder: $root"
Write-Host "Database found: data\globovets.sqlite"
Write-Host "IMPORTANT: Stop the bot before continuing. Press Y only after the bot window is closed."
$answer = Read-Host "Is the bot stopped"
if ($answer -notmatch "^(Y|y|Д|д)$") { throw "Cancelled by user. No files were changed." }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$parent = Split-Path -Path $root -Parent
$backup = Join-Path $parent ("globovets-321-backup-" + $stamp)
$temp = Join-Path $env:TEMP ("globovets40-inplace-" + $stamp)
New-Item -ItemType Directory -Path $backup -Force | Out-Null
New-Item -ItemType Directory -Path $temp -Force | Out-Null

try {
    Write-Host "Creating a full backup (including .env and SQLite data)..."
    Get-ChildItem -LiteralPath $root -Force | Where-Object { $_.Name -ne "node_modules" } | Copy-Item -Destination $backup -Recurse -Force

    $base = "https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovets%204.0/"
    $files = @("index.js", "legacy.js", "package.json", "package-lock.json", "README.md")
    foreach ($file in $files) {
        Write-Host ("Downloading " + $file + "...")
        $target = Join-Path $temp $file
        Invoke-WebRequest -UseBasicParsing -Uri ($base + [Uri]::EscapeDataString($file)) -OutFile $target
        if (-not (Test-Path -LiteralPath $target) -or (Get-Item -LiteralPath $target).Length -lt 20) {
            throw ("Download failed or file is too small: " + $file)
        }
    }

    $newPackage = Get-Content -LiteralPath (Join-Path $temp "package.json") -Raw | ConvertFrom-Json
    if ($newPackage.version -ne "4.0.0") { throw "Downloaded package is not version 4.0.0." }
    if ((Get-Item -LiteralPath (Join-Path $temp "legacy.js")).Length -lt 100000) { throw "Downloaded legacy.js failed validation." }

    Write-Host "Replacing program files only. Existing data and .env are not touched..."
    foreach ($file in $files) {
        Copy-Item -LiteralPath (Join-Path $temp $file) -Destination (Join-Path $root $file) -Force
    }

    Push-Location $root
    try {
        Write-Host "Installing version 4.0 dependencies..."
        & npm install --no-audit --no-fund
        if ($LASTEXITCODE -ne 0) { throw "npm install failed." }

        Write-Host "Checking JavaScript syntax..."
        & npm run check
        if ($LASTEXITCODE -ne 0) { throw "npm run check failed." }
    }
    finally {
        Pop-Location
    }

    if (-not (Test-Path -LiteralPath $dbPath)) { throw "Database file is unexpectedly missing after update." }
    if (-not (Test-Path -LiteralPath $envPath)) { throw ".env is unexpectedly missing after update." }

    Write-Host ""
    Write-Host "UPDATE COMPLETED: EXISTING FOLDER IS NOW GLOBOVETS 4.0" -ForegroundColor Green
    Write-Host ("Folder: " + $root)
    Write-Host ("Backup: " + $backup)
    Write-Host "SQLite database and .env were preserved in place."
    Write-Host "Start the bot from THIS folder using npm start or the existing start BAT."
}
catch {
    Write-Host ""
    Write-Host ("UPDATE FAILED: " + $_.Exception.Message) -ForegroundColor Red
    Write-Host "Your full pre-update backup is here:"
    Write-Host $backup
    Write-Host "The data folder and .env were not targeted by the update."
    throw
}
finally {
    if (Test-Path -LiteralPath $temp) {
        Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
