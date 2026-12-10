# Verificador del Lab 9: completitud de la entrega de costos y migracion.
# Uso: .\labs\09-costos\verify-lab09.ps1  (no necesita emuladores)
$ErrorActionPreference = "Continue"

$entrega = Join-Path $PSScriptRoot "entrega.md"
if (-not (Test-Path $entrega)) { Write-Host "[FAIL] No existe $entrega. Copia la plantilla primero."; exit 1 }
$content = Get-Content $entrega -Raw

$script:ok = 0
$script:fail = 0
function Check([string]$name, [scriptblock]$block) {
    try {
        & $block | Out-Null
        Write-Host "[PASS] $name"
        $script:ok++
    } catch {
        Write-Host "[FAIL] $name"
        Write-Host "       $($_.Exception.Message)"
        $script:fail++
    }
}

Check "Seccion Inventario y costos" {
    if ($content -notmatch "(?m)^## Inventario y costos") { throw "Falta la seccion ## Inventario y costos" }
}
Check "Seccion Comparacion de escenarios" {
    if ($content -notmatch "(?m)^## Comparaci[oó]n de escenarios") { throw "Falta la seccion de comparacion" }
}
Check "Seccion Estrategia de migracion" {
    if ($content -notmatch "(?m)^## Estrategia de migraci[oó]n") { throw "Falta la seccion de estrategia" }
}
Check "Tabla con al menos 6 recursos y fila con cifras" {
    $rows = ($content -split "`n") | Where-Object { $_ -match "^\|\s*[^|]+\|\s*\d" }
    if ($rows.Count -lt 6) { throw "Solo hay $($rows.Count) fila(s) de recursos con cantidad numerica (se piden 6)" }
}
Check "Subtotal mensual numerico mayor que cero" {
    $m = [regex]::Match($content, "Subtotal mensual:\s*USD\s*([\d]+(?:[.,]\d+)?)")
    if (-not $m.Success) { throw "No encuentro 'Subtotal mensual: USD <numero>'" }
    $value = [double]($m.Groups[1].Value -replace ",", ".")
    if ($value -le 0) { throw "El subtotal es 0: rellena la tabla" }
}
Check "Dos escenarios comparados con cifra" {
    if ($content -notmatch "Escenario A[^\n]*\d") { throw "Falta la cifra del Escenario A" }
    if ($content -notmatch "Escenario B[^\n]*\d") { throw "Falta la cifra del Escenario B" }
}
Check "Al menos 4 componentes con estrategia de las 7 Rs" {
    $valid = "rehost|replatform|repurchase|refactor|relocate|retain|retire"
    $lines = ($content -split "`n") | Where-Object { $_ -match "^\s*[-*]\s+.+:\s*($valid)\b" }
    if ($lines.Count -lt 4) { throw "Solo hay $($lines.Count) componente(s) con una R valida (se piden 4)" }
}
Check "Supuestos documentados" {
    if ($content -notmatch "(?m)^## Supuestos") { throw "Falta la seccion ## Supuestos" }
    if ($content -notmatch "us-east-1|regi[oó]n") { throw "Indica la region usada" }
    if ($content -notmatch "\d{4}-\d{2}-\d{2}") { throw "Indica la fecha de consulta de precios" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
