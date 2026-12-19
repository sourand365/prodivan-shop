@echo off
setlocal
cd /d "%~dp0"
title GLOBOVETS 4.0 - ONE CLICK INSTALL
echo.
echo ==========================================
echo        GLOBOVETS 4.0 INSTALLER
echo ==========================================
echo.
where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo PowerShell was not found.
  pause
  exit /b 1
)
where node.exe >nul 2>&1
if errorlevel 1 (
  echo Node.js 20 or newer is required.
  echo Install it from https://nodejs.org/ and run this installer again.
  pause
  exit /b 1
)
where npm.cmd >nul 2>&1
if errorlevel 1 (
  echo npm was not found. Reinstall Node.js 20 or newer.
  pause
  exit /b 1
)
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $base=(Get-Location).Path; $dest=Join-Path $base 'Globovets-4.0-NEW'; $tmp=Join-Path $env:TEMP ('globovets40-'+[guid]::NewGuid().ToString('N')); $zip=Join-Path $tmp 'source.zip'; New-Item -ItemType Directory -Path $tmp -Force | Out-Null; try { Write-Host 'Downloading the current 4.0 source from GitHub...' -ForegroundColor Cyan; Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/sourand365/prodivan-shop/archive/refs/heads/main.zip' -OutFile $zip; Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force; $src=Join-Path $tmp 'prodivan-shop-main/Globovets 4.0'; if (!(Test-Path (Join-Path $src 'index.js'))) { throw 'The 4.0 source folder was not found in the GitHub archive.' }; if (Test-Path $dest) { $stamp=Get-Date -Format 'yyyyMMdd-HHmmss'; $backup=$dest+'.backup-'+$stamp; Write-Host ('Saving previous installation to '+$backup); Copy-Item -LiteralPath $dest -Destination $backup -Recurse -Force }; New-Item -ItemType Directory -Path $dest -Force | Out-Null; Get-ChildItem -LiteralPath $src -Force | Where-Object { $_.Name -notin @('.env','data','node_modules','backups') } | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $dest -Recurse -Force }; if (!(Test-Path (Join-Path $dest '.env')) -and (Test-Path (Join-Path $src '.env.example'))) { Copy-Item (Join-Path $src '.env.example') (Join-Path $dest '.env.example') }; Write-Host 'Installing Node.js packages...' -ForegroundColor Cyan; Push-Location $dest; try { npm install; if ($LASTEXITCODE -ne 0) { throw 'npm install failed.' }; Write-Host 'Checking JavaScript syntax...' -ForegroundColor Cyan; npm run check; if ($LASTEXITCODE -ne 0) { throw 'Syntax check failed. The installation is present, but do not start the bot until the error is fixed.' } } finally { Pop-Location }; Write-Host ''; Write-Host ('Installation folder: '+$dest) -ForegroundColor Green; if (!(Test-Path (Join-Path $dest '.env'))) { Write-Host 'Create .env and add BOT_TOKEN before starting the bot.' -ForegroundColor Yellow }; Write-Host 'Installer completed.' -ForegroundColor Green } finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }"
if errorlevel 1 (
  echo.
  echo INSTALLATION FAILED. Read the error above.
  pause
  exit /b 1
)
echo.
echo Installation process finished. Check the messages above.
pause
