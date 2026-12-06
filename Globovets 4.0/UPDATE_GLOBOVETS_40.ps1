$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host ''
Write-Host '=== GLOBOVETS 4.0 UPDATE ===' -ForegroundColor Cyan
Write-Host 'Останови работающего бота сочетанием Ctrl+C.'
Read-Host 'После остановки нажми Enter'

$root = (Get-Location).Path
if (-not (Test-Path (Join-Path $root 'package.json'))) {
  $default = Join-Path $env:USERPROFILE 'Desktop\globovets-standalone-4.0'
  $entered = Read-Host "Папка установки (Enter = $default)"
  if ($entered) { $root = $entered } else { $root = $default }
}
if (-not (Test-Path $root)) { New-Item -ItemType Directory -Path $root -Force | Out-Null }
$root = [System.IO.Path]::GetFullPath($root)
$leaf = Split-Path $root -Leaf
if ($leaf -notmatch '4[._ -]?0') {
  Write-Host "Выбрана папка '$root'." -ForegroundColor Yellow
  $confirm = Read-Host 'Чтобы продолжить именно в этой копии, введи 4.0'
  if ($confirm -ne '4.0') { throw 'Обновление отменено. Выбери отдельную папку для Глобовец 4.0.' }
}
if ((Test-Path (Join-Path $root 'package.json')) -and (Test-Path (Join-Path $root 'legacy.js'))) {
  $existing = Get-Content (Join-Path $root 'package.json') -Raw | ConvertFrom-Json
  if ($existing.version -eq '3.2.1' -and $leaf -notmatch '4[._ -]?0') {
    Write-Host 'Похоже, выбрана папка старой версии или копия без пометки 4.0.' -ForegroundColor Red
    throw 'Чтобы защитить оригинал 3.2.1, переименуй свою копию в globovets-standalone-4.0 и запусти обновлятор из неё.'
  }
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupRoot = Join-Path (Split-Path $root -Parent) ('globovets-4.0-backup-' + $stamp)
$temp = Join-Path $env:TEMP ('globovets-4.0-download-' + $stamp)
New-Item -ItemType Directory -Path $temp -Force | Out-Null
$hasProject = (Test-Path (Join-Path $root 'package.json')) -or (Test-Path (Join-Path $root 'legacy.js'))
if ($hasProject) {
  New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
  Write-Host 'Создаю полную резервную копию текущей папки...' -ForegroundColor Yellow
  & robocopy $root $backupRoot /E /XD (Join-Path $root 'node_modules') /R:1 /W:1 /NFL /NDL /NJH /NJS | Out-Null
  if ($LASTEXITCODE -ge 8) { throw 'Не удалось создать резервную копию. Обновление отменено.' }
}

$files = @('index.js','legacy.js','package.json','package-lock.json','README.md','.env.example','START_GLOBOVETS_40.bat','UPDATE_GLOBOVETS_40.bat','UPDATE_GLOBOVETS_40.ps1')
$baseUrl = 'https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovets%204.0/'
try {
  foreach ($file in $files) {
    Write-Host ('Скачиваю ' + $file + '...')
    $target = Join-Path $temp $file
    Invoke-WebRequest -UseBasicParsing -Uri ($baseUrl + [Uri]::EscapeDataString($file)) -OutFile $target
    if (-not (Test-Path $target) -or (Get-Item $target).Length -lt 10) { throw ('Файл пустой или повреждён: ' + $file) }
  }
  foreach ($file in $files) { Copy-Item (Join-Path $temp $file) (Join-Path $root $file) -Force }
  Remove-Item (Join-Path $root 'START_GLOBOVETS_321.bat') -Force -ErrorAction SilentlyContinue
  Remove-Item (Join-Path $root 'UPDATE_GLOBOVETS_321.ps1') -Force -ErrorAction SilentlyContinue
  if (-not (Test-Path (Join-Path $root '.env')) -and (Test-Path (Join-Path $root '.env.example'))) {
    Copy-Item (Join-Path $root '.env.example') (Join-Path $root '.env')
    Write-Host 'Создан .env. Впиши BOT_TOKEN перед запуском.' -ForegroundColor Yellow
  }
  Push-Location $root
  Write-Host 'Устанавливаю зависимости...' -ForegroundColor Yellow
  & npm install
  if ($LASTEXITCODE -ne 0) { throw 'npm install завершился с ошибкой.' }
  Write-Host 'Проверяю синтаксис...' -ForegroundColor Yellow
  & npm run check
  if ($LASTEXITCODE -ne 0) { throw 'npm run check не пройден.' }
  Pop-Location
  Write-Host ''
  Write-Host 'GLOBOVETS 4.0 UPDATE COMPLETED!' -ForegroundColor Green
  if ($hasProject) { Write-Host ('Резервная копия: ' + $backupRoot) }
  Write-Host '.env и data\globovets.sqlite сохранены.'
  Write-Host 'Для запуска используй START_GLOBOVETS_40.bat.'
}
catch {
  if ((Get-Location).Path -eq $root) { Pop-Location }
  Write-Host ''
  Write-Host ('ОШИБКА: ' + $_.Exception.Message) -ForegroundColor Red
  if ($hasProject -and (Test-Path $backupRoot)) {
    Write-Host 'Возвращаю предыдущую копию файлов...' -ForegroundColor Yellow
    & robocopy $backupRoot $root /E /R:1 /W:1 /NFL /NDL /NJH /NJS | Out-Null
  }
  throw
}
finally {
  if (Test-Path $temp) { Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue }
}
