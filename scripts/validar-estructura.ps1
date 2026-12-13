# Valida estructura y consistencia del repositorio del curso.
# Uso: .\scripts\validar-estructura.ps1   (exit 0 = OK, exit 1 = errores)
$ErrorActionPreference = "Stop"
$raiz = Split-Path $PSScriptRoot -Parent
$errores = @()

# 1. Cada lab tiene README
foreach ($lab in Get-ChildItem (Join-Path $raiz "labs") -Directory) {
    if (-not (Test-Path (Join-Path $lab.FullName "README.md"))) { $errores += "Lab sin README: labs/$($lab.Name)" }
}

# 2. Scripts .ps1 en ASCII (PowerShell 5.1 rompe acentos sin BOM)
foreach ($f in Get-ChildItem $raiz -Recurse -Filter *.ps1 | Where-Object { $_.FullName -notmatch '\\\.(archify|tools|git)\\' }) {
    $contenido = Get-Content $f.FullName -Raw
    if ($contenido -match '[^\x00-\x7F]') { $errores += "No ASCII: $($f.FullName.Replace($raiz + '\', ''))" }
}

# 3. JSON validos
foreach ($f in Get-ChildItem $raiz -Recurse -Filter *.json | Where-Object { $_.FullName -notmatch '\\\.(archify|tools|git)\\' }) {
    try { Get-Content $f.FullName -Raw | ConvertFrom-Json | Out-Null }
    catch { $errores += "JSON invalido: $($f.FullName.Replace($raiz + '\', ''))" }
}

# 4. Version del emulador coherente entre la fuente y la documentacion
. (Join-Path $raiz "scripts\emulador-version.ps1")
foreach ($doc in @("README.md", "docs\instalacion.md", "SECURITY_BASELINE.md", "AGENTS.md")) {
    $ruta = Join-Path $raiz $doc
    if (-not (Test-Path $ruta)) { continue }
    $texto = Get-Content $ruta -Raw
    if ($texto -match "aws-emulator:\d+\.\d+\.\d+|AWS Emulator \d+\.\d+\.\d+") {
        if ($texto -notmatch [regex]::Escape($EmulatorVersion)) { $errores += "Version del emulador desactualizada en $doc (esperada $EmulatorVersion)" }
    }
}

# 5. Los verificadores de emulador usan el preflight (excepto Lab 0 y Lab 9)
foreach ($f in Get-ChildItem (Join-Path $raiz "labs") -Recurse -Filter "verify-*.ps1") {
    if ($f.Name -in @("verify-lab00.ps1", "verify-lab09.ps1")) { continue }
    if ((Get-Content $f.FullName -Raw) -notmatch "assert-entorno-local") { $errores += "Verificador sin preflight: $($f.FullName.Replace($raiz + '\', ''))" }
}

# 6. Manifiesto del curso coherente con las carpetas de labs
$manifiesto = Get-Content (Join-Path $raiz "course\course.json") -Raw | ConvertFrom-Json
$rutas = @($manifiesto.labs | ForEach-Object { $_.ruta })
foreach ($lab in Get-ChildItem (Join-Path $raiz "labs") -Directory) {
    $rel = "labs/$($lab.Name)"
    if ($rutas -notcontains $rel) { $errores += "Lab fuera del manifiesto: $rel" }
}
foreach ($ruta in $rutas) {
    if (-not (Test-Path (Join-Path $raiz $ruta))) { $errores += "Ruta del manifiesto no existe: $ruta" }
}

if ($errores.Count -gt 0) {
    Write-Host "[FAIL] Estructura con $($errores.Count) error(es):"
    $errores | ForEach-Object { Write-Host "  - $_" }
    exit 1
}
Write-Host "[OK] Estructura valida"
exit 0
