# Verificador del Lab 5: DynamoDB con GSI y backup, e instancia RDS disponible.
# Uso: .\labs\05-bases-de-datos\verify-lab05.ps1  (con el entorno del emulador cargado)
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

Check "Tabla nimbus-metrics ACTIVE" {
    $t = & $aws dynamodb describe-table --table-name nimbus-metrics --query "Table.TableStatus" --output text
    if ($LASTEXITCODE -ne 0) { throw "La tabla no existe" }
    if ($t -ne "ACTIVE") { throw "Estado actual: $t" }
}
Check "Indice por-cliente existe" {
    $idx = & $aws dynamodb describe-table --table-name nimbus-metrics --query "Table.GlobalSecondaryIndexes[].IndexName" --output text
    if ($LASTEXITCODE -ne 0) { throw "No se pudo describir la tabla" }
    if (($idx -join " ") -notmatch "por-cliente") { throw "No hay GSI por-cliente" }
}
Check "Dos items en la tabla" {
    $count = & $aws dynamodb scan --table-name nimbus-metrics --query "Count" --output text
    if ($LASTEXITCODE -ne 0) { throw "No se pudo escanear la tabla" }
    if ([int]$count -lt 2) { throw "Solo hay $count item(s)" }
}
Check "Backup de la tabla disponible" {
    $arn = & $aws dynamodb list-backups --query "BackupSummaries[?TableName=='nimbus-metrics' && BackupStatus=='AVAILABLE'].BackupArn | [0]" --output text
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron listar los backups" }
    if (-not $arn -or $arn -eq "None") { throw "No hay ningun backup AVAILABLE de nimbus-metrics" }
    $status = & $aws dynamodb describe-backup --backup-arn $arn --query "BackupDescription.BackupDetails.BackupStatus" --output text
    if ($status -ne "AVAILABLE") { throw "Estado del backup: $status" }
}
Check "Instancia RDS nimbus-db disponible" {
    $status = & $aws rds describe-db-instances --db-instance-identifier nimbus-db --query "DBInstances[].DBInstanceStatus" --output text
    if ($LASTEXITCODE -ne 0) { throw "La instancia no existe" }
    if ($status -notmatch "available") { throw "Estado actual: $status (espera con aws rds wait db-instance-available)" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
