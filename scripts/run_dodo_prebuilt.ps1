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
Write-Host 'Preparando Node 22 aislado para Nutri TEST...'
$arch = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
switch ($arch) {
  'AMD64' { $platform='x64'; $hash='4263b6f719b291ceec663d4416100e745429f3981e76eb97d362409e635e3366' }
  'ARM64' { $platform='arm64'; $hash='05f458a6f16a9f035b1ee8e007416892b081fc3e3ce89f8f60feba99a8efae61' }
  'x86' { $platform='x86'; $hash='84d57b85e8e4feb8331359194863713979278f5d27e1c50a2cd9a83aacfb532d' }
  default { throw "Arquitectura desconocida: $arch" }
}
$nodeName = "node-v22.24.0-win-$platform"
$cache = Join-Path $qaRoot '.nutri-dodo-qa'
$zipPath = Join-Path $cache "$nodeName.zip"
$ProgressPreference = 'SilentlyContinue'
if (!(Test-Path -LiteralPath $zipPath) -or (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash -ne $hash) {
  Write-Host 'Descargando Node portable de nodejs.org. No modifica la instalacion de Windows.'
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  Invoke-WebRequest -UseBasicParsing -Uri "https://nodejs.org/download/release/v22.24.0/$nodeName.zip" -OutFile $zipPath
}
if ((Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash -ne $hash) { throw 'No se pudo verificar la descarga de Node. Prueba detenida.' }
$runtime = Join-Path $env:TEMP ('NutriQA-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $runtime | Out-Null
try {
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  [IO.Compression.ZipFile]::ExtractToDirectory($zipPath,$runtime)
  $bin = Join-Path $runtime $nodeName
  $env:Path = "$bin;$env:Path"
  $nodeExe = Join-Path $bin 'node.exe'
  $version = & $nodeExe --version
  if ($version -ne 'v22.24.0') { throw 'No se pudo iniciar Node portable.' }
  Write-Host "Node portable verificado $version"
  if (!(Get-Command java -ErrorAction SilentlyContinue)) { throw 'No se encontro Java para Firestore.' }
  $env:NUTRI_TEST_SERVER = Join-Path $packageRoot 'tools/serve_web_qa.py'
  $env:NUTRI_TEST_PYTHON = if (Get-Command py -ErrorAction SilentlyContinue) { 'py' } elseif (Get-Command python -ErrorAction SilentlyContinue) { 'python' } else { throw 'Falta Python 3.' }
  $pythonCommand = 'node .nutri-dodo-qa/serve-test.cjs'
  Copy-Item -LiteralPath (Join-Path $packageRoot 'tools/serve-test.cjs') -Destination (Join-Path $cache 'serve-test.cjs') -Force
Set-Location $qaRoot
Invoke-Checked $nodeExe @('tools/prepare_dodo_qa.cjs')
$npmCli = Join-Path $bin 'node_modules/npm/bin/npm-cli.js'
$runner = Join-Path $packageRoot 'tools/run-functions.cjs'
Invoke-Checked $nodeExe @($runner,$npmCli)
$env:NUTRI_DODO_QA_WEB_ROOT = Join-Path $packageRoot 'build/web'
$emulatorArgs = @('-y','firebase-tools@latest','emulators:exec','--only','functions,firestore','--project','demo-nutri-dodo','--config','firebase.dodo-qa.json','--export-on-exit=.nutri-dodo-qa/emulator-data')
if (Test-Path '.nutri-dodo-qa/emulator-data/firebase-export-metadata.json') {
  $emulatorArgs += '--import=.nutri-dodo-qa/emulator-data'
}
$emulatorArgs += $pythonCommand
Write-Host 'Mantene esta ventana abierta. La app se abrira en http://127.0.0.1:18765/'
$npxCli = Join-Path $bin 'node_modules/npm/bin/npx-cli.js'
Invoke-Checked $nodeExe (@($npxCli) + $emulatorArgs)

} finally {
  if (Test-Path -LiteralPath $runtime) { Remove-Item -LiteralPath $runtime -Recurse -Force -ErrorAction SilentlyContinue }
}
