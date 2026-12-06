@echo off
setlocal
cd /d "%~dp0"
title GLOBOVETS 4.0
echo.
echo === GLOBOVETS 4.0 ===
echo.
if not exist ".env" (
  echo Не найден .env. Скопируй .env.example в .env и укажи BOT_TOKEN.
  pause
  exit /b 1
)
where node.exe >nul 2>&1
if errorlevel 1 (
  echo Не найден Node.js 20 или новее.
  pause
  exit /b 1
)
call npm run check
if errorlevel 1 (
  echo Проверка кода не пройдена.
  pause
  exit /b 1
)
call npm start
pause
