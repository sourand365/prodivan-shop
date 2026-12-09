@echo off
setlocal
cd /d "%~dp0"
title GLOBOVETS 4.0.0 TO 4.0.1 LOCAL UPDATE
echo.
echo ============================================
echo   GLOBOVETS 4.0.0 TO 4.0.1 LOCAL UPDATE
echo ============================================
echo.
if not exist "%~dp0UPDATE_FROM_LOCAL_PACKAGE.ps1" (
  echo UPDATE_FROM_LOCAL_PACKAGE.ps1 was not found.
  echo Extract the complete GitHub ZIP archive first.
  pause
  exit /b 1
)
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0UPDATE_FROM_LOCAL_PACKAGE.ps1"
if errorlevel 1 (
  echo.
  echo Update failed. Check the message above.
  pause
  exit /b 1
)
echo.
echo Finished.
pause
