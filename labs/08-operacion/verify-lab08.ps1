# Verificador del Lab 8: SNS con suscripcion, metrica, alarma en ALARM y logs.
# Uso: .\labs\08-operacion\verify-lab08.ps1  (con el entorno del emulador cargado)
$ErrorActionPreference = "Continue"

$aws = "C:\Program Files\Amazon\AWSCLIV2\aws.exe"
if (-not (Test-Path $aws)) {
    $cmd = Get-Command aws -ErrorAction SilentlyContinue
    if ($cmd) { $aws = $cmd.Source } else { Write-Host "[FAIL] AWS CLI no encontrada"; exit 1 }
}
if (-not $env:AWS_ENDPOINT_URL) { Write-Host "[FAIL] Carga el entorno: . .\scripts\use-aws-emulator.ps1"; exit 1 }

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

Check "Topic SNS nimbus-alertas existe" {
    $topics = & $aws sns list-topics --query "Topics[].TopicArn" --output text
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron listar los temas" }
    if (($topics -join " ") -notmatch "nimbus-alertas") { throw "No existe nimbus-alertas" }
}
Check "Suscripcion SQS nimbus-cola en el topic" {
    $subs = (& $aws sns list-subscriptions --output json | ConvertFrom-Json).Subscriptions
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron listar las suscripciones" }
    $match = $subs | Where-Object { $_.Protocol -eq "sqs" -and $_.Endpoint -match "nimbus-cola" }
    if (-not $match) { throw "No hay suscripcion sqs hacia nimbus-cola" }
}
Check "Metrica Latencia con datos" {
    $start = (Get-Date).AddMinutes(-15).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    $end = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    $points = & $aws cloudwatch get-metric-statistics --namespace Nimbus/Lab --metric-name Latencia --start-time $start --end-time $end --period 60 --statistics Average --query "Datapoints" --output json
    if ($LASTEXITCODE -ne 0) { throw "No se pudo consultar la metrica" }
    if (($points | ConvertFrom-Json).Count -lt 1) { throw "La metrica Latencia no tiene datapoints" }
}
Check "Alarma latencia-alta en ALARM con accion SNS" {
    $alarm = (& $aws cloudwatch describe-alarms --alarm-names latencia-alta --output json | ConvertFrom-Json).MetricAlarms | Select-Object -First 1
    if ($LASTEXITCODE -ne 0 -or -not $alarm) { throw "La alarma no existe" }
    if ($alarm.StateValue -ne "ALARM") { throw "Estado actual: $($alarm.StateValue) (se espera ALARM con Latencia > 100)" }
    if (-not ($alarm.AlarmActions -match "nimbus-alertas")) { throw "La alarma no tiene accion SNS a nimbus-alertas" }
}
Check "Log group /nimbus/app con el evento" {
    $messages = & $aws logs get-log-events --log-group-name /nimbus/app --log-stream-name sesion-1 --query "events[].message" --output text
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron leer los logs" }
    if (($messages -join " ") -notmatch "Latencia alta") { throw "El evento esperado no esta en los logs" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
