# Verificador del Lab 6: data lake en S3, catalogo de Glue y consulta Athena.
# Uso: .\labs\06-analitica\verify-lab06.ps1  (con el entorno del emulador cargado)
$ErrorActionPreference = "Continue"

$aws = "C:\Program Files\Amazon\AWSCLIV2\aws.exe"
if (-not (Test-Path $aws)) {
    $cmd = Get-Command aws -ErrorAction SilentlyContinue
    if ($cmd) { $aws = $cmd.Source } else { Write-Host "[FAIL] AWS CLI no encontrada"; exit 1 }
}
& (Join-Path $PSScriptRoot "..\..\scripts\assert-entorno-local.ps1")
if ($LASTEXITCODE -ne 0) { exit 1 }

$script:ok = 0
$script:fail = 0
function Check([string]$name, [scriptblock]$block) {
    $global:LASTEXITCODE = 0
    try {
        $out = & $block 2>&1
        if ($LASTEXITCODE -ne 0) { throw ($out | Out-String) }
        Write-Host "[PASS] $name"
        $script:ok++
    } catch {
        Write-Host "[FAIL] $name"
        ($_.Exception.Message -split "`n") | Where-Object { $_.Trim() } | ForEach-Object { Write-Host "       $($_.Trim())" }
        $script:fail++
    }
}

$bucket = "nimbus-athena-lab06"

Check "Bucket del data lake existe" { & $aws s3api head-bucket --bucket $bucket }
Check "CSV de ventas en S3" { & $aws s3api head-object --bucket $bucket --key "ventas/ventas.csv" }
Check "Base de datos nimbus-lab06 en Glue" { & $aws glue get-database --name nimbus-lab06 }
Check "Tabla ventas registrada con columnas" {
    $cols = & $aws glue get-table --database-name nimbus-lab06 --name ventas --query "Table.StorageDescriptor.Columns[].Name" --output text
    if ($LASTEXITCODE -ne 0) { throw "La tabla no existe" }
    $list = ($cols -join " ").Trim()
    foreach ($c in @("pedido", "cliente", "total")) {
        if ($list -notmatch $c) { throw "Falta la columna $c (tiene: $list)" }
    }
}
Check "Consulta Athena exitosa con el agregado correcto" {
    $q = & $aws athena start-query-execution --query-string "SELECT cliente, SUM(total) AS total FROM ventas GROUP BY cliente" --query-execution-context Database=nimbus-lab06 --result-configuration OutputLocation="s3://$bucket/results/" --query "QueryExecutionId" --output text
    if ($LASTEXITCODE -ne 0 -or -not $q) { throw "No se pudo lanzar la consulta" }
    $state = ""
    for ($i = 0; $i -lt 10; $i++) {
        $state = & $aws athena get-query-execution --query-execution-id $q --query "QueryExecution.Status.State" --output text
        if ($state -eq "SUCCEEDED") { break }
        if ($state -in @("FAILED", "CANCELLED")) { break }
        Start-Sleep -Seconds 1
    }
    if ($state -ne "SUCCEEDED") { throw "La consulta termino en estado: $state" }
    $data = (& $aws athena get-query-results --query-execution-id $q --output json | ConvertFrom-Json).ResultSet.Rows
    $pares = @()
    foreach ($fila in $data) {
        $vals = @($fila.Data.VarCharValue)
        if ($vals.Count -ge 2 -and $vals[0] -ne "cliente") { $pares += "$($vals[0])=$($vals[1])" }
    }
    $esperado = @("acme=170", "globex=80")
    foreach ($e in $esperado) { if ($pares -notcontains $e) { throw "Falta $e en el resultado: $($pares -join ', ')" } }
    if (@($pares).Count -ne $esperado.Count) { throw "Resultado con filas de mas: $($pares -join ', ')" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
