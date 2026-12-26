$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
function Invoke-Checked([string]$Command, [string[]]$Arguments) {
  & $Command @Arguments
  if ($LASTEXITCODE -ne 0) { throw "$Command fallo (codigo $LASTEXITCODE)." }
}
Write-Host 'NUTRIKUAA NUTRI | DODO TEST | Solo datos ficticios'
Write-Host 'No se despliega nada en Firebase ni se afectan las dos aplicaciones publicas.'
foreach ($name in @('node', 'npm.cmd', 'npx.cmd', 'java', 'flutter', 'dart')) {
  if (-not (Get-Command $name -ErrorAction SilentlyContinue)) { throw "Falta $name. No se publico ni se activo nada." }
}
$nodeVersion = & node --version
if ($nodeVersion -notmatch '^v22\.') { throw 'El servidor requiere Node 22. No se modificara tu instalacion.' }
$pythonCommand = if (Get-Command py -ErrorAction SilentlyContinue) { 'py -3 -I tools/serve_web_qa.py --dodo-test' } elseif (Get-Command python -ErrorAction SilentlyContinue) { 'python -I tools/serve_web_qa.py --dodo-test' } else { throw 'Falta Python 3.' }
Invoke-Checked 'node' @('tools/prepare_dodo_qa.cjs')
Invoke-Checked 'npm.cmd' @('install','--prefix','functions','--engine-strict','--ignore-scripts','--no-audit','--no-fund')
Invoke-Checked 'npm.cmd' @('test','--prefix','functions')
Invoke-Checked 'flutter' @('pub','get')
Invoke-Checked 'dart' @('run','tools/setup_sqlite_web.dart')
Invoke-Checked 'flutter' @('build','web','--release','--pwa-strategy=none','--no-web-resources-cdn','--dart-define-from-file=.nutri-dodo-qa/dart-defines.json')
if (Get-Command py -ErrorAction SilentlyContinue) {
  Invoke-Checked 'py' @('-3','-I','tools/build_web_pwa.py')
} else {
  Invoke-Checked 'python' @('-I','tools/build_web_pwa.py')
}
$emulatorArgs = @('-y','firebase-tools@latest','emulators:exec','--only','functions,firestore','--project','demo-nutri-dodo','--config','firebase.dodo-qa.json','--export-on-exit=.nutri-dodo-qa/emulator-data')
if (Test-Path '.nutri-dodo-qa/emulator-data/firebase-export-metadata.json') {
  $emulatorArgs += '--import=.nutri-dodo-qa/emulator-data'
}
$emulatorArgs += $pythonCommand
Write-Host 'Mantiene esta ventana abierta. La app se abrira en http://127.0.0.1:18765/'
Invoke-Checked 'npx.cmd' $emulatorArgs
