@echo off
setlocal
cd /d "%~dp0"
title GLOBOVETS 4.0.0 TO 4.0.1 UPDATE
echo.
echo ============================================
echo   GLOBOVETS 4.0.0 TO 4.0.1 IN-PLACE UPDATE
echo ============================================
echo.
where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo PowerShell was not found.
  pause
  exit /b 1
)
set "SCRIPT=%TEMP%\GLOBOVETS_UPDATE_40_TO_401.ps1"
del "%SCRIPT%" >nul 2>&1
echo Downloading updater from GitHub API...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $h=@{'User-Agent'='Globovets-Updater';'Accept'='application/vnd.github+json'}; $r=Invoke-RestMethod -Headers $h -Uri 'https://api.github.com/repos/sourand365/prodivan-shop/contents/UPDATE_GLOBOVETS_401.ps1?ref=main'; if($r.encoding -ne 'base64'){throw 'Unexpected GitHub API response'}; [IO.File]::WriteAllBytes('%SCRIPT%',[Convert]::FromBase64String(($r.content -replace '\s','')))"
if errorlevel 1 goto failed
if not exist "%SCRIPT%" goto failed
for %%A in ("%SCRIPT%") do if %%~zA LSS 3000 goto failed
findstr /C:"GLOBOVETS 4.0.0 TO 4.0.1 IN-PLACE UPDATER" "%SCRIPT%" >nul
if errorlevel 1 goto failed
echo Updater verified. Starting...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
if errorlevel 1 goto failed
echo.
echo Update completed. Press any key to close.
pause >nul
exit /b 0
:failed
echo.
echo Update failed or updater could not be downloaded.
echo Your SQLite database and .env have not been intentionally changed.
pause
exit /b 1
