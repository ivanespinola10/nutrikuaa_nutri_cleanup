param([switch]$BrowserPilot)
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$tests = @(Get-ChildItem -Path 'functions/test/*.test.js' -File | ForEach-Object { $_.FullName })
if ($tests.Count -eq 0) { throw 'Faltan pruebas' }
node --test @tests
if ($LASTEXITCODE -ne 0) { throw 'Fallaron las pruebas' }
node scripts/nutri-preflight.cjs
if ($LASTEXITCODE -ne 0) { throw 'Revisar configuracion local' }
$pathEnv = (Resolve-Path 'functions/.env.nutrikuaa-nutri').Path
$before = [System.IO.File]::ReadAllBytes($pathEnv)
$license = Read-Host 'Pega la misma clave piloto LIVE de Nutri' -AsSecureString
try {
    $credential = New-Object System.Net.NetworkCredential("", $license)
    try {
        $credential.Password | node scripts/firebase-pilot.cjs prepare
        if ($LASTEXITCODE -ne 0) { throw 'Piloto no preparado' }
        npx.cmd -y firebase-tools@latest deploy --only functions:nutriLicense --project nutrikuaa-nutri --non-interactive
        if ($LASTEXITCODE -ne 0) { throw 'Revisar despliegue' }
    } finally {
        [System.IO.File]::WriteAllBytes($pathEnv, $before)
    }
    if ($BrowserPilot) { return }
    $credential.Password | node scripts/firebase-pilot.cjs verify
    if ($LASTEXITCODE -ne 0) { throw 'Prueba incompleta. No repetir sin revisar instancias.' }
} finally {
    $credential = $null
    $license.Dispose()
}
