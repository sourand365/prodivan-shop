$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

Write-Host "============================================"
Write-Host "  GLOBOVETS 4.2 IN-PLACE UPDATE"
Write-Host "============================================"
Write-Host ""

$root = (Get-Location).Path
if (!(Test-Path (Join-Path $root "index.js")) -or !(Test-Path (Join-Path $root "legacy.js"))) {
    $entered = Read-Host "Enter the full path to the existing Globovets folder"
    if ([string]::IsNullOrWhiteSpace($entered)) { throw "Folder path was not provided." }
    $root = $entered.Trim('"')
}
if (!(Test-Path (Join-Path $root "index.js")) -or !(Test-Path (Join-Path $root "legacy.js"))) {
    throw "index.js or legacy.js was not found. No files were changed."
}

$confirm = Read-Host "Confirm the bot is stopped. Type Y to continue"
if ($confirm -notmatch '^(Y|YES)$') { throw "Update cancelled. Stop the bot before updating." }

$base = "https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovetc%204.2"
$files = @(
    @{ Path = "index.js"; Url = "$base/index.js" },
    @{ Path = "legacy.js"; Url = "$base/legacy.js" },
    @{ Path = "package.json"; Url = "$base/package.json" },
    @{ Path = "package-lock.json"; Url = "$base/package-lock.json" },
    @{ Path = "assets/template_day.png"; Url = "$base/assets/template_day.png" },
    @{ Path = "assets/template_week.png"; Url = "$base/assets/template_week.png" },
    @{ Path = "assets/template_month.png"; Url = "$base/assets/template_month.png" },
    @{ Path = "assets/calendar_december_2026.png"; Url = "$base/assets/calendar_december_2026.png" },
    @{ Path = "assets/calendar_january_2027.png"; Url = "$base/assets/calendar_january_2027.png" },
    @{ Path = "assets/calendar_february_2027.png"; Url = "$base/assets/calendar_february_2027.png" }
)

$temp = Join-Path $env:TEMP ("globovets42_" + [Guid]::NewGuid().ToString("N"))
$backup = Join-Path $root ("backup_globovets_42_" + (Get-Date -Format "yyyyMMdd_HHmmss"))
New-Item -ItemType Directory -Path $temp | Out-Null
$changed = @()
$backupCreated = $false

try {
    $node = Get-Command node.exe -ErrorAction SilentlyContinue
    if (!$node) { throw "Node.js 20 or newer is required." }

    Write-Host "Downloading and validating update files..."
    foreach ($item in $files) {
        $target = Join-Path $temp ($item.Path -replace "/", "_")
        Invoke-WebRequest -UseBasicParsing -Uri $item.Url -OutFile $target
        $minimumSize = 1000
        if ($item.Path -eq "package.json") { $minimumSize = 100 }
        if (!(Test-Path $target) -or (Get-Item $target).Length -lt $minimumSize) {
            throw ("Downloaded file is missing or too small: " + $item.Path)
        }
        if ($item.Path -like "*.png") {
            $bytes = [System.IO.File]::ReadAllBytes($target)
            if ($bytes.Length -lt 8 -or $bytes[0] -ne 137 -or $bytes[1] -ne 80 -or $bytes[2] -ne 78 -or $bytes[3] -ne 71) {
                throw ("Invalid PNG file: " + $item.Path)
            }
        }
    }

    & node.exe --check (Join-Path $temp "index.js")
    if ($LASTEXITCODE -ne 0) { throw "index.js syntax check failed. No installed files were changed." }
    & node.exe --check (Join-Path $temp "legacy.js")
    if ($LASTEXITCODE -ne 0) { throw "legacy.js syntax check failed. No installed files were changed." }
    & node.exe -e "JSON.parse(require('fs').readFileSync(process.argv[1], 'utf8'))" (Join-Path $temp "package.json")
    if ($LASTEXITCODE -ne 0) { throw "package.json validation failed. No installed files were changed." }
    & node.exe -e "JSON.parse(require('fs').readFileSync(process.argv[1], 'utf8'))" (Join-Path $temp "package-lock.json")
    if ($LASTEXITCODE -ne 0) { throw "package-lock.json validation failed. No installed files were changed." }

    New-Item -ItemType Directory -Path $backup | Out-Null
    $backupCreated = $true
    foreach ($item in $files) {
        $destination = Join-Path $root $item.Path
        $backupPath = Join-Path $backup $item.Path
        $backupDir = Split-Path -Parent $backupPath
        if (!(Test-Path $backupDir)) { New-Item -ItemType Directory -Path $backupDir -Force | Out-Null }
        if (Test-Path $destination) { Copy-Item -LiteralPath $destination -Destination $backupPath -Force }
    }

    Write-Host "Installing 4.2 files..."
    foreach ($item in $files) {
        $source = Join-Path $temp ($item.Path -replace "/", "_")
        $destination = Join-Path $root $item.Path
        $destinationDir = Split-Path -Parent $destination
        if (!(Test-Path $destinationDir)) { New-Item -ItemType Directory -Path $destinationDir -Force | Out-Null }
        $changed += $item.Path
        Copy-Item -LiteralPath $source -Destination $destination -Force
    }

    Push-Location $root
    try {
        & npm.cmd run check
        $checkCode = $LASTEXITCODE
    } finally {
        Pop-Location
    }
    if ($checkCode -ne 0) { throw "npm run check failed. Previous application files will be restored." }

    Write-Host ""
    Write-Host "UPDATE COMPLETED."
    Write-Host "Updated application files, 3 card templates and 3 winter calendar templates."
    Write-Host "SQLite data, .env and all existing records were not touched."
    Write-Host ("Backup: " + $backup)
    Write-Host "Restart the bot with: npm start"
}
catch {
    Write-Host ""
    Write-Host ("UPDATE FAILED: " + $_.Exception.Message) -ForegroundColor Red
    if ($changed.Count -gt 0 -and $backupCreated -and (Test-Path $backup)) {
        Write-Host "Restoring previous application files..."
        foreach ($relativePath in $changed) {
            $old = Join-Path $backup $relativePath
            $destination = Join-Path $root $relativePath
            if (Test-Path $old) {
                Copy-Item -LiteralPath $old -Destination $destination -Force
            } elseif (Test-Path $destination) {
                Remove-Item -LiteralPath $destination -Force
            }
        }
        Write-Host "Rollback finished."
    }
    throw
}
finally {
    if (Test-Path $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
