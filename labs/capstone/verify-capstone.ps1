# Verificador del Capstone: pipeline SQS -> Lambda -> DynamoDB con evento SNS.
# Uso: .\labs\capstone\verify-capstone.ps1  (con el entorno del emulador cargado)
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

Check "Tabla nimbus-pedidos ACTIVE" {
    $s = & $aws dynamodb describe-table --table-name nimbus-pedidos --query "Table.TableStatus" --output text
    if ($LASTEXITCODE -ne 0) { throw "La tabla no existe" }
    if ($s -ne "ACTIVE") { throw "Estado: $s" }
}
Check "Topic nimbus-eventos existe" {
    $topics = & $aws sns list-topics --query "Topics[].TopicArn" --output text
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron listar los temas" }
    if (($topics -join " ") -notmatch "nimbus-eventos") { throw "No existe nimbus-eventos" }
}
Check "Funcion nimbus-procesador con endpoint del emulador" {
    $cfg = (& $aws lambda get-function-configuration --function-name nimbus-procesador --output json | ConvertFrom-Json)
    if ($LASTEXITCODE -ne 0) { throw "La funcion no existe" }
    $envs = $cfg.Environment.Variables
    if (-not $envs.AWS_ENDPOINT_URL) { throw "Falta AWS_ENDPOINT_URL en la configuracion" }
    if (-not $envs.TOPIC_ARN) { throw "Falta TOPIC_ARN en la configuracion" }
}
Check "Event source mapping habilitado hacia la cola" {
    $mapping = (& $aws lambda list-event-source-mappings --function-name nimbus-procesador --output json | ConvertFrom-Json).EventSourceMappings | Select-Object -First 1
    if ($LASTEXITCODE -ne 0 -or -not $mapping) { throw "No se pudieron listar los mappings" }
    if ($mapping.State -ne "Enabled") { throw "Estado del mapping: $($mapping.State)" }
    $queue = & $aws sqs get-queue-url --queue-name nimbus-pedidos-cola --query QueueUrl --output text
    $qarn = & $aws sqs get-queue-attributes --queue-url $queue --attribute-names QueueArn --query "Attributes.QueueArn" --output text
    if ($mapping.EventSourceArn -ne $qarn) { throw "El mapping apunta a $($mapping.EventSourceArn), no a nimbus-pedidos-cola" }
}
function Test-Pedido([string]$id, [string]$total) {
    for ($i = 0; $i -lt 15; $i++) {
        $items = (& $aws dynamodb scan --table-name nimbus-pedidos --output json | ConvertFrom-Json).Items
        if ($LASTEXITCODE -ne 0) { throw "No se pudo leer la tabla" }
        $item = $items | Where-Object { $_.pedido_id.S -eq $id }
        if ($item) {
            if ($item.total.N -ne $total) { throw "Total de $id es $($item.total.N), se esperaba $total" }
            return
        }
        Start-Sleep -Seconds 2
    }
    throw "$id no aparece en la tabla tras 30 s (revisa la funcion y el mapping)"
}
Check "Pedido P-1 procesado con total 120" { Test-Pedido "P-1" "120" }
Check "Pedido P-2 procesado con total 80" { Test-Pedido "P-2" "80" }

Write-Host "[LIMITE] El evento SNS no es observable en el emulador: su entrega no se prueba."
Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
