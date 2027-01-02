$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

Write-Host "============================================"
Write-Host "  GLOBOVETS 4.1 IN-PLACE UPDATE"
Write-Host "============================================"
Write-Host ""

$root = (Get-Location).Path
if (!(Test-Path (Join-Path $root "index.js")) -or !(Test-Path (Join-Path $root "legacy.js"))) {
    $candidate = Split-Path -Parent $MyInvocation.MyCommand.Path
    if ((Test-Path (Join-Path $candidate "index.js")) -and (Test-Path (Join-Path $candidate "legacy.js"))) {
        $root = $candidate
    } else {
        $entered = Read-Host "Enter the full path to the running Globovets folder"
        if ([string]::IsNullOrWhiteSpace($entered)) { throw "Folder path was not provided." }
        $root = $entered.Trim('"')
    }
}
if (!(Test-Path (Join-Path $root "index.js")) -or !(Test-Path (Join-Path $root "legacy.js"))) {
    throw "index.js or legacy.js was not found. No files were changed."
}
$assets = Join-Path $root "assets"
if (!(Test-Path $assets)) { New-Item -ItemType Directory -Path $assets | Out-Null }

$base = "https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovets%204.1"
$files = @(
    @{ Path = "index.js"; Url = "$base/index.js" },
    @{ Path = "legacy.js"; Url = "$base/legacy.js" },
    @{ Path = "assets/template_day.png"; Url = "$base/assets/template_day.png" },
    @{ Path = "assets/template_week.png"; Url = "$base/assets/template_week.png" },
    @{ Path = "assets/template_month.png"; Url = "$base/assets/template_month.png" }
)

$temp = Join-Path $env:TEMP ("globovets41_" + [Guid]::NewGuid().ToString("N"))
$backup = Join-Path $root ("backup_globovets_41_" + (Get-Date -Format "yyyyMMdd_HHmmss"))
New-Item -ItemType Directory -Path $temp | Out-Null
$changed = @()

try {
    Write-Host "Downloading update files..."
    foreach ($item in $files) {
        $target = Join-Path $temp ($item.Path -replace "/", "_")
        Invoke-WebRequest -UseBasicParsing -Uri $item.Url -OutFile $target
        if (!(Test-Path $target) -or (Get-Item $target).Length -lt 1000) {
            throw ("Downloaded file is missing or too small: " + $item.Path)
        }
        if ($item.Path -like "*.png") {
            $bytes = [System.IO.File]::ReadAllBytes($target)
            if ($bytes.Length -lt 8 -or $bytes[0] -ne 137 -or $bytes[1] -ne 80 -or $bytes[2] -ne 78 -or $bytes[3] -ne 71) {
                throw ("Invalid PNG file: " + $item.Path)
            }
        }
    }

    $node = Get-Command node -ErrorAction SilentlyContinue
    if ($node) {
        & node --check (Join-Path $temp "index.js")
        if ($LASTEXITCODE -ne 0) { throw "index.js syntax check failed. No files were changed." }
        & node --check (Join-Path $temp "legacy.js")
        if ($LASTEXITCODE -ne 0) { throw "legacy.js syntax check failed. No files were changed." }
    } else {
        Write-Host "Node.js was not found; syntax check skipped."
    }

    New-Item -ItemType Directory -Path $backup | Out-Null
    foreach ($item in $files) {
        $destination = Join-Path $root $item.Path
        $backupPath = Join-Path $backup $item.Path
        $backupDir = Split-Path -Parent $backupPath
        if (!(Test-Path $backupDir)) { New-Item -ItemType Directory -Path $backupDir -Force | Out-Null }
        if (Test-Path $destination) { Copy-Item -LiteralPath $destination -Destination $backupPath -Force }
    }

    Write-Host "Installing files..."
    foreach ($item in $files) {
        $source = Join-Path $temp ($item.Path -replace "/", "_")
        $destination = Join-Path $root $item.Path
        $destinationDir = Split-Path -Parent $destination
        if (!(Test-Path $destinationDir)) { New-Item -ItemType Directory -Path $destinationDir -Force | Out-Null }
        Copy-Item -LiteralPath $source -Destination $destination -Force
        $changed += $item.Path
    }

    Write-Host ""
    Write-Host "UPDATE COMPLETED."
    Write-Host "Updated: index.js, legacy.js and 3 PNG templates."
    Write-Host "SQLite database and .env were not touched."
    Write-Host ("Backup: " + $backup)
    Write-Host "Restart the bot to load the update."
}
catch {
    Write-Host ""
    Write-Host ("UPDATE FAILED: " + $_.Exception.Message) -ForegroundColor Red
    if ($changed.Count -gt 0 -and (Test-Path $backup)) {
        Write-Host "Restoring files from backup..."
        foreach ($path in $changed) {
            $old = Join-Path $backup $path
            $destination = Join-Path $root $path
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
