@echo off
setlocal
cd /d "%~dp0"
title GLOBOVETS IN-PLACE UPDATE V2
echo.
echo ============================================
echo   GLOBOVETS IN-PLACE UPDATE V2
echo ============================================
echo.
echo This is the new V2 launcher.
where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo PowerShell was not found.
  pause
  exit /b 1
)
set "SCRIPT=%TEMP%\GLOBOVETS_INPLACE_V2_20261207.ps1"
del "%SCRIPT%" >nul 2>&1
echo Downloading ASCII-only updater V2...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $u='https://raw.githubusercontent.com/sourand365/prodivan-shop/b0db66dc55ad21a5c5a150f8e7b79bd8b7e72b1d/Globovets'+[char]37+'204.0/UPDATE_EXISTING_321_TO_40.ps1?v=V2-20261207'; Invoke-WebRequest -UseBasicParsing -Uri $u -OutFile '%SCRIPT%'"
if errorlevel 1 goto failed
if not exist "%SCRIPT%" goto failed
for %%A in ("%SCRIPT%") do if %%~zA LSS 4000 goto failed
findstr /C:"ASCII-ONLY IN-PLACE UPDATER V2" "%SCRIPT%" >nul
if errorlevel 1 goto failed
echo Correct V2 updater verified. Starting...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
if errorlevel 1 goto failed
echo.
echo Update finished. Press any key to close.
pause >nul
exit /b 0
:failed
echo.
echo The V2 updater could not be downloaded or verified.
echo No database or .env files were intentionally changed.
pause
exit /b 1
