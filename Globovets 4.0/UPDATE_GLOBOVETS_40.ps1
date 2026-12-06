$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Write-Host ""
Write-Host "=== GLOBOVETS 4.0 UPDATE ===" -ForegroundColor Cyan

$sourceRoot = [System.IO.Path]::GetFullPath((Get-Location).Path)
$sourceLeaf = Split-Path $sourceRoot -Leaf
if ($sourceLeaf -match "4[._ -]?0") {
  $root = $sourceRoot
} else {
  $root = Join-Path (Split-Path $sourceRoot -Parent) "globovets-standalone-4.0"
  Write-Host ("Using separate folder: " + $root) -ForegroundColor Yellow
}
$root = [System.IO.Path]::GetFullPath($root)
if (-not (Test-Path $root)) { New-Item -ItemType Directory -Path $root -Force | Out-Null }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupRoot = Join-Path (Split-Path $root -Parent) ("globovets-4.0-backup-" + $stamp)
$temp = Join-Path $env:TEMP ("globovets-4.0-download-" + $stamp)
$pushDone = $false
$hasTargetProject = (Test-Path (Join-Path $root "package.json")) -or (Test-Path (Join-Path $root "legacy.js"))

try {
  New-Item -ItemType Directory -Path $temp -Force | Out-Null
  if ($sourceRoot -ne $root) {
    if (-not (Test-Path (Join-Path $root ".env")) -and (Test-Path (Join-Path $sourceRoot ".env"))) {
      Copy-Item (Join-Path $sourceRoot ".env") (Join-Path $root ".env")
    }
    if (-not (Test-Path (Join-Path $root "data")) -and (Test-Path (Join-Path $sourceRoot "data"))) {
      Write-Host "Copying data from selected copy..."
      & robocopy (Join-Path $sourceRoot "data") (Join-Path $root "data") /E /R:1 /W:1 /NFL /NDL /NJH /NJS | Out-Null
      if ($LASTEXITCODE -ge 8) { throw "Could not copy data. Source was not changed." }
    }
  }
  if ($hasTargetProject) {
    New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
    Write-Host "Creating backup..."
    & robocopy $root $backupRoot /E /XD (Join-Path $root "node_modules") /R:1 /W:1 /NFL /NDL /NJH /NJS | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Could not create backup. Update cancelled." }
  }
  $files = @("index.js","legacy.js","package.json","package-lock.json","README.md",".env.example","START_GLOBOVETS_40.bat","UPDATE_GLOBOVETS_40.bat","UPDATE_GLOBOVETS_40.ps1")
  $baseUrl = "https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovets%204.0/"
  foreach ($file in $files) {
    Write-Host ("Downloading " + $file + "...")
    $target = Join-Path $temp $file
    Invoke-WebRequest -UseBasicParsing -Uri ($baseUrl + [Uri]::EscapeDataString($file)) -OutFile $target
    if (-not (Test-Path $target) -or (Get-Item $target).Length -lt 10) { throw ("Downloaded file is empty: " + $file) }
  }
  foreach ($file in $files) { Copy-Item (Join-Path $temp $file) (Join-Path $root $file) -Force }
  if (-not (Test-Path (Join-Path $root ".env")) -and (Test-Path (Join-Path $root ".env.example"))) {
    Copy-Item (Join-Path $root ".env.example") (Join-Path $root ".env")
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
  Write-Host "Original 3.2.1 folder was not modified."
  Write-Host "Run START_GLOBOVETS_40.bat from the 4.0 folder."
}
catch {
  if ($pushDone) { Pop-Location; $pushDone = $false }
  Write-Host ""
  Write-Host ("ERROR: " + $_.Exception.Message) -ForegroundColor Red
  if ($hasTargetProject -and (Test-Path $backupRoot)) {
    Write-Host "Restoring backup..."
    & robocopy $backupRoot $root /E /R:1 /W:1 /NFL /NDL /NJH /NJS | Out-Null
  }
  throw
}
finally {
  if (Test-Path $temp) { Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue }
}
