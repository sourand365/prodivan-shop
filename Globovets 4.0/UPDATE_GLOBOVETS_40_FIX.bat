@echo off
setlocal
cd /d "%~dp0"
title GLOBOVETS 4.0 UPDATE - FIXED
echo.
echo === GLOBOVETS 4.0 UPDATE - FIXED ===
echo.
set "SCRIPT=%TEMP%\GLOBOVETS_40_FIXED_2cb5d01.ps1"
del "%SCRIPT%" >nul 2>&1
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $u='https://raw.githubusercontent.com/sourand365/prodivan-shop/35a16aa8e2b0e4d9001104fbdc1266d41c97ff23/Globovets'+[char]37+'204.0/UPDATE_GLOBOVETS_40.ps1'; Invoke-WebRequest -UseBasicParsing -Uri $u -OutFile '%SCRIPT%'"
if errorlevel 1 goto failed
if not exist "%SCRIPT%" goto failed
for %%A in ("%SCRIPT%") do if %%~zA LSS 4200 goto failed
echo Downloaded fixed script. Running...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
if errorlevel 1 goto failed
echo.
echo Update complete. Press any key.
pause >nul
exit /b 0
:failed
echo.
echo Could not download or run the fixed updater.
pause
exit /b 1
