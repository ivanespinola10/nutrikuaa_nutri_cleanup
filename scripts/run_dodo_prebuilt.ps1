$ErrorActionPreference = 'Stop'
$packageRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$qaRoot = Join-Path $env:USERPROFILE 'Nutri-Dodo-QA'
function Invoke-Checked([string]$Command, [string[]]$Arguments) {
  & $Command @Arguments
  if ($LASTEXITCODE -ne 0) { throw "$Command fallo (codigo $LASTEXITCODE)." }
}
Write-Host 'NUTRIKUAA NUTRI - DODO TEST | SOLO DATOS FICTICIOS'
Write-Host 'Sin Flutter. No se despliega ni se cambia ninguna aplicacion publica.'
$manifest = Get-Content (Join-Path $packageRoot 'DODO-QA-BUILD.json') -Raw | ConvertFrom-Json
foreach ($item in $manifest.files.PSObject.Properties) {
  $file = Join-Path $packageRoot $item.Name
  if (!(Test-Path -LiteralPath $file -PathType Leaf) -or (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant() -ne $item.Value) {
    throw "Paquete incompleto o modificado: $($item.Name)"
  }
}
$publicKeyPath = Join-Path $qaRoot '.nutri-dodo-qa/public-key.txt'
if (!(Test-Path $publicKeyPath) -or (Get-Content $publicKeyPath -Raw).Trim() -ne $manifest.key) {
  throw 'La clave publica local no coincide con este build. No generes otra clave.'
}
if (!(Test-Path (Join-Path $qaRoot 'functions/.secret.local'))) { throw 'Falta el archivo privado de la preparacion anterior. No lo compartas.' }
foreach ($name in @('node', 'npm.cmd', 'npx.cmd', 'java')) {
  if (-not (Get-Command $name -ErrorAction SilentlyContinue)) { throw "Falta $name. No se hizo ninguna activacion." }
}
$nodeVersion = & node --version
if ($nodeVersion -notmatch '^v(22|24)\.') { throw 'Se requiere Node 22 o 24 para el emulador QA.' }
if ($nodeVersion -match '^v24\.') { Write-Host 'Aviso: el emulador usa Node 24 local; el runtime de produccion es Node 22.' }
$server = Join-Path $packageRoot 'tools/serve_web_qa.py'
$pythonCommand = if (Get-Command py -ErrorAction SilentlyContinue) { 'py -3 -I "' + $server + '" --dodo-test' } elseif (Get-Command python -ErrorAction SilentlyContinue) { 'python -I "' + $server + '" --dodo-test' } else { throw 'Falta Python 3.' }
Set-Location $qaRoot
Invoke-Checked 'node' @('tools/prepare_dodo_qa.cjs')
Invoke-Checked 'npm.cmd' @('install','--prefix','functions','--ignore-scripts','--no-audit','--no-fund')
Invoke-Checked 'npm.cmd' @('test','--prefix','functions')
$env:NUTRI_DODO_QA_WEB_ROOT = Join-Path $packageRoot 'build/web'
$emulatorArgs = @('-y','firebase-tools@latest','emulators:exec','--only','functions,firestore','--project','demo-nutri-dodo','--config','firebase.dodo-qa.json','--export-on-exit=.nutri-dodo-qa/emulator-data')
if (Test-Path '.nutri-dodo-qa/emulator-data/firebase-export-metadata.json') {
  $emulatorArgs += '--import=.nutri-dodo-qa/emulator-data'
}
$emulatorArgs += $pythonCommand
Write-Host 'Mantiene esta ventana abierta. La app se abrira en http://127.0.0.1:18765/'
Invoke-Checked 'npx.cmd' $emulatorArgs
