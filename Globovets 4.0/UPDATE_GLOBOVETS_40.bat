@echo off
setlocal
cd /d "%~dp0"
title GLOBOVETS 4.0 UPDATE
echo.
echo === GLOBOVETS 4.0 UPDATE ===
echo.
set "SCRIPT=%TEMP%\UPDATE_GLOBOVETS_40.ps1"
del "%SCRIPT%" >nul 2>&1
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $u='https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovets'+[char]37+'204.0/UPDATE_GLOBOVETS_40.ps1?v=4004'; Invoke-WebRequest -UseBasicParsing -Uri $u -OutFile '%SCRIPT%'"
if errorlevel 1 goto failed
if not exist "%SCRIPT%" goto failed
for %%A in ("%SCRIPT%") do if %%~zA LSS 4200 goto failed
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
if errorlevel 1 goto failed
echo.
echo Update complete. Press any key.
pause >nul
exit /b 0
:failed
echo.
echo Could not download or run the updater.
pause
exit /b 1
