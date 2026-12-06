@echo off
setlocal
cd /d "%~dp0"
title UPDATE EXISTING GLOBOVETS 3.2.1 TO 4.0
echo.
echo ============================================
echo   UPDATE EXISTING GLOBOVETS 3.2.1 TO 4.0
echo ============================================
echo.
where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo PowerShell was not found.
  pause
  exit /b 1
)
set "SCRIPT=%TEMP%\UPDATE_EXISTING_GLOBOVETS_321_TO_40.ps1"
del "%SCRIPT%" >nul 2>&1
echo Downloading the in-place updater...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $u='https://raw.githubusercontent.com/sourand365/prodivan-shop/9cb171961b0a519a3696b6f9e2954d585c4ea778/Globovets'+[char]37+'204.0/UPDATE_EXISTING_321_TO_40.ps1'; Invoke-WebRequest -UseBasicParsing -Uri $u -OutFile '%SCRIPT%'"
if errorlevel 1 goto failed
if not exist "%SCRIPT%" goto failed
for %%A in ("%SCRIPT%") do if %%~zA LSS 4000 goto failed
echo Updater downloaded. Starting...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
if errorlevel 1 goto failed
echo.
echo Update finished. Press any key to close.
pause >nul
exit /b 0
:failed
echo.
echo The updater could not be downloaded or completed.
echo No database or .env files were intentionally changed.
pause
exit /b 1
