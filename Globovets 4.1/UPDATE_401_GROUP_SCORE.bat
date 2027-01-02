@echo off
setlocal
cd /d "%~dp0"
echo ============================================
echo   GLOBOVETS 4.0.1 GROUP SCORE PATCH
echo ============================================
set "PS1=%TEMP%\GLOBOVETS_401_GROUP_SCORE_%RANDOM%.ps1"
echo Downloading updater...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$u='https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovec%%204.0.1/UPDATE_401_GROUP_SCORE.ps1'; Invoke-WebRequest -UseBasicParsing -Uri $u -OutFile '%PS1%'"
if errorlevel 1 (
  echo ERROR: Could not download updater.
  pause
  exit /b 1
)
for %%A in ("%PS1%") do if %%~zA LSS 1500 (
  echo ERROR: Downloaded updater is incomplete.
  del "%PS1%" >nul 2>&1
  pause
  exit /b 1
)
findstr /C:"GLOBOVETS 4.0.1 GROUP SCORE PATCH" "%PS1%" >nul
if errorlevel 1 (
  echo ERROR: Updater validation failed.
  del "%PS1%" >nul 2>&1
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
set "RESULT=%ERRORLEVEL%"
del "%PS1%" >nul 2>&1
if not "%RESULT%"=="0" (
  echo.
  echo PATCH FAILED. See the error above.
) else (
  echo.
  echo Patch completed successfully.
)
pause
exit /b %RESULT%
