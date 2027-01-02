$ErrorActionPreference = "Stop"
# ASCII-ONLY IN-PLACE UPDATER V2
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host ""
Write-Host "=== UPDATE EXISTING GLOBOVETS 3.2.1 TO 4.0 ==="
$root = [System.IO.Path]::GetFullPath((Get-Location).Path)
$packagePath = Join-Path $root "package.json"
$dbPath = Join-Path $root "data\globovets.sqlite"
$envPath = Join-Path $root ".env"

if (-not (Test-Path -LiteralPath $packagePath)) { throw "package.json not found. Open the existing bot folder first." }
if (-not (Test-Path -LiteralPath $dbPath)) { throw "SQLite database not found. No files were changed." }
if (-not (Test-Path -LiteralPath $envPath)) { throw ".env not found. No files were changed." }

$package = Get-Content -LiteralPath $packagePath -Raw | ConvertFrom-Json
if ($package.version -ne "3.2.1") { throw ("Expected version 3.2.1; found " + $package.version + ". No files were changed.") }
if (-not (Test-Path (Join-Path $root "legacy.js")) -or -not (Test-Path (Join-Path $root "index.js"))) { throw "index.js or legacy.js not found. No files were changed." }

Write-Host ("Target folder: " + $root)
Write-Host "SQLite database and .env found."
Write-Host "STOP THE BOT before continuing."
$answer = Read-Host "Is the bot stopped? Enter Y to continue"
if ($answer -cne "Y" -and $answer -cne "y") { throw "Cancelled. No files were changed." }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$parent = Split-Path -Path $root -Parent
$backup = Join-Path $parent ("globovets-321-backup-" + $stamp)
$temp = Join-Path $env:TEMP ("globovets40-inplace-" + $stamp)
New-Item -ItemType Directory -Path $backup -Force | Out-Null
New-Item -ItemType Directory -Path $temp -Force | Out-Null

try {
    Write-Host "Creating full backup, including database and settings..."
    Get-ChildItem -LiteralPath $root -Force | Where-Object { $_.Name -ne "node_modules" } | Copy-Item -Destination $backup -Recurse -Force

    $base = "https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovets%204.0/"
    $files = @("index.js", "legacy.js", "package.json", "package-lock.json", "README.md")
    foreach ($file in $files) {
        Write-Host ("Downloading " + $file)
        $target = Join-Path $temp $file
        Invoke-WebRequest -UseBasicParsing -Uri ($base + [Uri]::EscapeDataString($file)) -OutFile $target
        if (-not (Test-Path -LiteralPath $target) -or (Get-Item -LiteralPath $target).Length -lt 20) { throw ("Download failed: " + $file) }
    }

    $newPackage = Get-Content -LiteralPath (Join-Path $temp "package.json") -Raw | ConvertFrom-Json
    if ($newPackage.version -ne "4.0.0") { throw "Downloaded package is not version 4.0.0." }
    if ((Get-Item -LiteralPath (Join-Path $temp "legacy.js")).Length -lt 100000) { throw "Downloaded legacy.js failed validation." }

    Write-Host "Replacing program files only..."
    foreach ($file in $files) { Copy-Item -LiteralPath (Join-Path $temp $file) -Destination (Join-Path $root $file) -Force }

    Push-Location $root
    try {
        Write-Host "Installing dependencies..."
        & npm install --no-audit --no-fund
        if ($LASTEXITCODE -ne 0) { throw "npm install failed." }

        Write-Host "Checking JavaScript syntax..."
        & npm run check
        if ($LASTEXITCODE -ne 0) { throw "npm run check failed." }
    }
    finally { Pop-Location }

    if (-not (Test-Path -LiteralPath $dbPath)) { throw "Database file is missing after update." }
    if (-not (Test-Path -LiteralPath $envPath)) { throw ".env file is missing after update." }

    Write-Host ""
    Write-Host "UPDATE COMPLETED. Existing folder is now version 4.0."
    Write-Host ("Folder: " + $root)
    Write-Host ("Backup: " + $backup)
    Write-Host "Database and .env were preserved."
    Write-Host "Start the bot from this same folder."
}
catch {
    Write-Host ""
    Write-Host ("UPDATE FAILED: " + $_.Exception.Message)
    Write-Host ("Backup folder: " + $backup)
    throw
}
finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
}
