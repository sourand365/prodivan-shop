@echo off
setlocal
cd /d "%~dp0"
title GLOBOVETS 4.2 IN-PLACE UPDATE
echo.
echo ============================================
echo       GLOBOVETS 4.2 IN-PLACE UPDATE
echo ============================================
echo.
where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo ERROR: PowerShell was not found.
  pause
  exit /b 1
)
where node.exe >nul 2>&1
if errorlevel 1 (
  echo ERROR: Node.js 20 or newer is required.
  pause
  exit /b 1
)
where npm.cmd >nul 2>&1
if errorlevel 1 (
  echo ERROR: npm was not found.
  pause
  exit /b 1
)
set "PS1=%TEMP%\GLOBOVETS_42_%RANDOM%_%RANDOM%.ps1"
echo Downloading updater from GitHub...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $u='https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovetc%%204.2/UPDATE_GLOBOVETS_42.ps1?v=08dc1190dae524361094c2393a9f4bc06fd38398'; Invoke-WebRequest -UseBasicParsing -Uri $u -OutFile '%PS1%'"
if errorlevel 1 (
  echo ERROR: Could not download updater. Check the GitHub path and internet connection.
  del "%PS1%" >nul 2>&1
  pause
  exit /b 1
)
for %%A in ("%PS1%") do if %%~zA LSS 3000 (
  echo ERROR: Downloaded updater is incomplete.
  del "%PS1%" >nul 2>&1
  pause
  exit /b 1
)
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
set "RESULT=%ERRORLEVEL%"
del "%PS1%" >nul 2>&1
echo.
if not "%RESULT%"=="0" (
  echo UPDATE FAILED. Read the error above.
) else (
  echo UPDATE COMPLETED. You can start Globovets now.
)
pause
exit /b %RESULT%
