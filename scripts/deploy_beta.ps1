param(
  [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'

function Invoke-Step {
  param(
    [Parameter(Mandatory = $true)][string]$Name,
    [Parameter(Mandatory = $true)][scriptblock]$Action
  )
  Write-Host ""
  Write-Host "==> $Name" -ForegroundColor Cyan
  & $Action
}

$expectedBranch = 'feature/public-beta-freemium'
$currentBranch = (git branch --show-current).Trim()
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($currentBranch)) {
  throw 'No se pudo determinar la rama Git actual.'
}
if ($currentBranch -ne $expectedBranch) {
  throw "Rama incorrecta: $currentBranch. Cambia a $expectedBranch antes de desplegar."
}

$status = git status --porcelain
if ($LASTEXITCODE -ne 0) {
  throw 'No se pudo verificar el estado del repositorio.'
}
if ($status) {
  throw 'El repositorio tiene cambios locales sin guardar. Haz commit o stash antes de desplegar.'
}

$configPath = Join-Path $PSScriptRoot '..\tester_firebase.local.json'
$configPath = (Resolve-Path $configPath -ErrorAction SilentlyContinue).Path
if (-not $configPath) {
  throw 'Falta tester_firebase.local.json. Copia tester_firebase.example.json y completa los datos de Firebase.'
}

$config = Get-Content $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
$required = @(
  'NUTRI_FIREBASE_API_KEY',
  'NUTRI_FIREBASE_APP_ID',
  'NUTRI_FIREBASE_SENDER_ID',
  'NUTRI_PRIVACY_CONTACT'
)
foreach ($key in $required) {
  $value = [string]$config.$key
  if ([string]::IsNullOrWhiteSpace($value) -or $value -match 'REEMPLAZAR|ejemplo\.com') {
    throw "Valor inválido o pendiente en tester_firebase.local.json: $key"
  }
}

Invoke-Step 'Verificar Flutter' {
  flutter --version
  if ($LASTEXITCODE -ne 0) { throw 'Flutter no está disponible.' }
}

Invoke-Step 'Verificar Firebase CLI' {
  firebase --version
  if ($LASTEXITCODE -ne 0) {
    throw 'Firebase CLI no está disponible. Instálalo o inicia una terminal donde firebase funcione.'
  }
}

Invoke-Step 'Instalar dependencias' {
  flutter pub get
  if ($LASTEXITCODE -ne 0) { throw 'flutter pub get falló.' }
}

if (-not $SkipTests) {
  Invoke-Step 'Analizar código' {
    flutter analyze --no-fatal-infos --no-fatal-warnings
    if ($LASTEXITCODE -ne 0) { throw 'flutter analyze falló.' }
  }

  Invoke-Step 'Ejecutar tests' {
    flutter test
    if ($LASTEXITCODE -ne 0) { throw 'flutter test falló.' }
  }
}

Invoke-Step 'Preparar SQLite Web' {
  dart run tools/setup_sqlite_web.dart
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo preparar SQLite Web.' }
}

Invoke-Step 'Compilar beta web' {
  flutter build web --release --dart-define-from-file="$configPath"
  if ($LASTEXITCODE -ne 0) { throw 'El build web falló.' }
}

Invoke-Step 'Desplegar reglas y Hosting en nutrikuaa-nutri' {
  firebase deploy --only "firestore:rules,hosting:nutri" --project nutrikuaa-nutri
  if ($LASTEXITCODE -ne 0) { throw 'Firebase deploy falló.' }
}

Write-Host ""
Write-Host 'Beta desplegada correctamente en Firebase.' -ForegroundColor Green
Write-Host 'Ejecuta ahora el smoke test de docs/TESTER_ACCESS.md con pacientes ficticios.'
