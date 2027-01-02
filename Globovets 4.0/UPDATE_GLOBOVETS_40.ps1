$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Write-Host ""
Write-Host "=== GLOBOVETS 4.0 UPDATE ===" -ForegroundColor Cyan

$sourceRoot = [System.IO.Path]::GetFullPath((Get-Location).Path)
$sourceLeaf = Split-Path -Path $sourceRoot -Leaf
if ($sourceLeaf -match "4[._ -]?0") {
    $root = $sourceRoot
} else {
    $parent = Split-Path -Path $sourceRoot -Parent
    $root = Join-Path -Path $parent -ChildPath "globovets-standalone-4.0"
    Write-Host ("Using separate folder: " + $root) -ForegroundColor Yellow
}
$root = [System.IO.Path]::GetFullPath($root)
if (-not (Test-Path -LiteralPath $root)) {
    New-Item -ItemType Directory -Path $root -Force | Out-Null
}

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$parentRoot = Split-Path -Path $root -Parent
$backupRoot = Join-Path -Path $parentRoot -ChildPath ("globovets-4.0-backup-" + $stamp)
$temp = Join-Path -Path $env:TEMP -ChildPath ("globovets-4.0-download-" + $stamp)
$hasTargetProject = (Test-Path (Join-Path $root "package.json")) -or (Test-Path (Join-Path $root "legacy.js"))
$pushDone = $false

try {
    New-Item -ItemType Directory -Path $temp -Force | Out-Null

    if ($sourceRoot -ne $root) {
        $sourceEnv = Join-Path $sourceRoot ".env"
        $targetEnv = Join-Path $root ".env"
        if ((Test-Path $sourceEnv) -and -not (Test-Path $targetEnv)) {
            Copy-Item -LiteralPath $sourceEnv -Destination $targetEnv
        }

        $sourceData = Join-Path $sourceRoot "data"
        $targetData = Join-Path $root "data"
        if ((Test-Path $sourceData) -and -not (Test-Path $targetData)) {
            Write-Host "Copying database and data from selected copy..."
            New-Item -ItemType Directory -Path $targetData -Force | Out-Null
            Get-ChildItem -LiteralPath $sourceData -Force | Copy-Item -Destination $targetData -Recurse -Force
        }
    }

    if ($hasTargetProject) {
        New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
        Write-Host "Creating backup..."
        Get-ChildItem -LiteralPath $root -Force | Where-Object { $_.Name -ne "node_modules" } | Copy-Item -Destination $backupRoot -Recurse -Force
    }

    $files = @("index.js","legacy.js","package.json","package-lock.json","README.md",".env.example","START_GLOBOVETS_40.bat","UPDATE_GLOBOVETS_40.bat","UPDATE_GLOBOVETS_40.ps1")
    $baseUrl = "https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovets%204.0/"
    foreach ($file in $files) {
        Write-Host ("Downloading " + $file + "...")
        $target = Join-Path $temp $file
        $url = $baseUrl + [Uri]::EscapeDataString($file)
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $target
        if (-not (Test-Path $target) -or (Get-Item $target).Length -lt 10) {
            throw ("Downloaded file is empty: " + $file)
        }
    }

    foreach ($file in $files) {
        Copy-Item -LiteralPath (Join-Path $temp $file) -Destination (Join-Path $root $file) -Force
    }

    $targetEnv = Join-Path $root ".env"
    $exampleEnv = Join-Path $root ".env.example"
    if (-not (Test-Path $targetEnv) -and (Test-Path $exampleEnv)) {
        Copy-Item -LiteralPath $exampleEnv -Destination $targetEnv
        Write-Host "Created .env. Add BOT_TOKEN before starting." -ForegroundColor Yellow
    }

    Push-Location $root
    $pushDone = $true
    Write-Host "Installing dependencies..."
    & npm ci
    if ($LASTEXITCODE -ne 0) { throw "npm ci failed." }

    Write-Host "Checking JavaScript syntax..."
    & npm run check
    if ($LASTEXITCODE -ne 0) { throw "npm run check failed." }

    Pop-Location
    $pushDone = $false
    Write-Host ""
    Write-Host "GLOBOVETS 4.0 UPDATE COMPLETED!" -ForegroundColor Green
    Write-Host ("Install folder: " + $root)
    if ($hasTargetProject) { Write-Host ("Backup folder: " + $backupRoot) }
    Write-Host "Original source folder was not modified."
    Write-Host "Run START_GLOBOVETS_40.bat from the 4.0 folder."
}
catch {
    if ($pushDone) {
        Pop-Location
        $pushDone = $false
    }
    Write-Host ""
    Write-Host ("ERROR: " + $_.Exception.Message) -ForegroundColor Red
    throw
}
finally {
    if (Test-Path $temp) {
        Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
