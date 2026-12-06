$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host ''
Write-Host '=== GLOBOVETS 4.0 UPDATE ===' -ForegroundColor Cyan
Write-Host 'Бот будет обновлён в отдельной папке 4.0. Версия 3.2.1 не изменяется.'
Write-Host ''

$sourceRoot = [System.IO.Path]::GetFullPath((Get-Location).Path)
$sourceLeaf = Split-Path $sourceRoot -Leaf
if ($sourceLeaf -match '4[._ -]?0') {
  $root = $sourceRoot
} else {
  $root = Join-Path (Split-Path $sourceRoot -Parent) 'globovets-standalone-4.0'
  Write-Host ('Создаю/использую отдельную папку: ' + $root) -ForegroundColor Yellow
}
$root = [System.IO.Path]::GetFullPath($root)
if (-not (Test-Path $root)) { New-Item -ItemType Directory -Path $root -Force | Out-Null }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupRoot = Join-Path (Split-Path $root -Parent) ('globovets-4.0-backup-' + $stamp)
$temp = Join-Path $env:TEMP ('globovets-4.0-download-' + $stamp)
$pushDone = $false
$hasTargetProject = (Test-Path (Join-Path $root 'package.json')) -or (Test-Path (Join-Path $root 'legacy.js'))

try {
  New-Item -ItemType Directory -Path $temp -Force | Out-Null

  # If launched from the user's existing copied 3.2.1 folder, carry over only
  # configuration and database into the new 4.0 directory. Never overwrite 3.2.1.
  if ($sourceRoot -ne $root) {
    if (-not (Test-Path (Join-Path $root '.env')) -and (Test-Path (Join-Path $sourceRoot '.env'))) {
      Copy-Item (Join-Path $sourceRoot '.env') (Join-Path $root '.env')
    }
    if (-not (Test-Path (Join-Path $root 'data')) -and (Test-Path (Join-Path $sourceRoot 'data'))) {
      Write-Host 'Переношу базу и данные из выбранной копии...' -ForegroundColor Yellow
      & robocopy (Join-Path $sourceRoot 'data') (Join-Path $root 'data') /E /R:1 /W:1 /NFL /NDL /NJH /NJS | Out-Null
      if ($LASTEXITCODE -ge 8) { throw 'Не удалось перенести папку data. Исходная копия не изменена.' }
    }
  }

  if ($hasTargetProject) {
    New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
    Write-Host 'Создаю резервную копию папки 4.0...' -ForegroundColor Yellow
    & robocopy $root $backupRoot /E /XD (Join-Path $root 'node_modules') /R:1 /W:1 /NFL /NDL /NJH /NJS | Out-Null
    if ($LASTEXITCODE -ge 8) { throw 'Не удалось создать резервную копию. Обновление отменено.' }
  }

  $files = @('index.js','legacy.js','package.json','package-lock.json','README.md','.env.example','START_GLOBOVETS_40.bat','UPDATE_GLOBOVETS_40.bat','UPDATE_GLOBOVETS_40.ps1')
  $baseUrl = 'https://raw.githubusercontent.com/sourand365/prodivan-shop/main/Globovets%204.0/'
  foreach ($file in $files) {
    Write-Host ('Скачиваю ' + $file + '...')
    $target = Join-Path $temp $file
    Invoke-WebRequest -UseBasicParsing -Uri ($baseUrl + [Uri]::EscapeDataString($file)) -OutFile $target
    if (-not (Test-Path $target) -or (Get-Item $target).Length -lt 10) { throw ('Файл пустой или повреждён: ' + $file) }
  }

  foreach ($file in $files) { Copy-Item (Join-Path $temp $file) (Join-Path $root $file) -Force }
  if (-not (Test-Path (Join-Path $root '.env')) -and (Test-Path (Join-Path $root '.env.example'))) {
    Copy-Item (Join-Path $root '.env.example') (Join-Path $root '.env')
    Write-Host 'Создан .env. Перед запуском укажи BOT_TOKEN.' -ForegroundColor Yellow
  }

  Push-Location $root
  $pushDone = $true
  Write-Host 'Устанавливаю зависимости...' -ForegroundColor Yellow
  & npm ci
  if ($LASTEXITCODE -ne 0) { throw 'npm ci завершился с ошибкой.' }
  Write-Host 'Проверяю синтаксис...' -ForegroundColor Yellow
  & npm run check
  if ($LASTEXITCODE -ne 0) { throw 'npm run check не пройден.' }
  Pop-Location
  $pushDone = $false

  Write-Host ''
  Write-Host 'GLOBOVETS 4.0 UPDATE COMPLETED!' -ForegroundColor Green
  Write-Host ('Папка 4.0: ' + $root)
  if ($hasTargetProject) { Write-Host ('Резервная копия: ' + $backupRoot) }
  Write-Host 'Исходная папка 3.2.1 не изменялась.'
  Write-Host 'Для запуска используй START_GLOBOVETS_40.bat в папке 4.0.'
}
catch {
  if ($pushDone) { Pop-Location; $pushDone = $false }
  Write-Host ''
  Write-Host ('ОШИБКА: ' + $_.Exception.Message) -ForegroundColor Red
  if ($hasTargetProject -and (Test-Path $backupRoot)) {
    Write-Host 'Возвращаю резервную копию файлов 4.0...' -ForegroundColor Yellow
    & robocopy $backupRoot $root /E /R:1 /W:1 /NFL /NDL /NJH /NJS | Out-Null
  }
  throw
}
finally {
  if (Test-Path $temp) { Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue }
}
