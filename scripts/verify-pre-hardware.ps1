$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
$python = Join-Path $projectRoot '.venv\Scripts\python.exe'
$flutter = 'D:\Storage\flutter\bin\flutter.bat'
Push-Location $projectRoot
try {
  $env:PYTHONPATH = Join-Path $projectRoot 'ml\src'
  & $python -m pytest backend/tests ml/tests -q
  if ($LASTEXITCODE -ne 0) { throw 'Python tests failed' }
  Push-Location mobile
  try {
    & $flutter analyze
    if ($LASTEXITCODE -ne 0) { throw 'Flutter analysis failed' }
    & $flutter test
    if ($LASTEXITCODE -ne 0) { throw 'Flutter tests failed' }
    & $flutter build apk --debug --target-platform android-arm64,android-arm
    if ($LASTEXITCODE -ne 0) { throw 'Android build failed' }
  } finally { Pop-Location }
} finally { Pop-Location }
