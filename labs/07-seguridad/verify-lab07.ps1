# Verificador del Lab 7: IAM minimo, KMS funcional y CloudTrail activo.
# Uso: .\labs\07-seguridad\verify-lab07.ps1  (con el entorno del emulador cargado)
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

Check "Usuaria nimbus-auditor con politica acotada" {
    $policies = & $aws iam list-attached-user-policies --user-name nimbus-auditor --query "AttachedPolicies[].PolicyName" --output text
    if ($LASTEXITCODE -ne 0) { throw "La usuaria no existe" }
    $list = ($policies -join " ").Trim()
    if ($list -notmatch "nimbus-auditor-listar") { throw "Falta la politica nimbus-auditor-listar (tiene: $list)" }
    if ($list -match "AdministratorAccess") { throw "Tiene AdministratorAccess: sobra privilegio" }
    $arn = & $aws iam list-attached-user-policies --user-name nimbus-auditor --query "AttachedPolicies[?PolicyName=='nimbus-auditor-listar'].PolicyArn | [0]" --output text
    $doc = & $aws iam get-policy-version --policy-arn $arn --version-id v1 --query "PolicyVersion.Document" --output json | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) { throw "No se pudo leer el documento de la politica" }
    $actions = @($doc.Statement | ForEach-Object { $_.Action }) | ForEach-Object { $_ }
    foreach ($a in $actions) { if ($a -ne "s3:ListAllMyBuckets") { throw "Accion no prevista en el lab: $a" } }
}
Check "Clave KMS con alias nimbus-lab habilitada" {
    $meta = (& $aws kms describe-key --key-id alias/nimbus-lab --output json | ConvertFrom-Json).KeyMetadata
    if ($LASTEXITCODE -ne 0) { throw "No existe el alias alias/nimbus-lab" }
    if ($meta.KeyState -ne "Enabled") { throw "Estado de la clave: $($meta.KeyState)" }
    $rot = & $aws kms get-key-rotation-status --key-id $meta.KeyId --query KeyRotationEnabled --output text
    if ($rot -ne "true") { throw "La rotacion de la clave no esta activa" }
}
Check "Cifrado y descifrado de ida y vuelta" {
    $blob = & $aws kms encrypt --key-id alias/nimbus-lab --plaintext "prueba verificador" --cli-binary-format raw-in-base64-out --query CiphertextBlob --output text
    if ($LASTEXITCODE -ne 0 -or -not $blob) { throw "Fallo el cifrado" }
    [IO.File]::WriteAllBytes("$env:TEMP\verify-blob.bin", [Convert]::FromBase64String($blob))
    $plain = & $aws kms decrypt --ciphertext-blob "fileb://$($env:TEMP -replace '\\','/')/verify-blob.bin" --query Plaintext --output text
    if ($LASTEXITCODE -ne 0) { throw "Fallo el descifrado" }
    $text = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($plain))
    if ($text -ne "prueba verificador") { throw "El texto descifrado no coincide: $text" }
}
Check "Trail nimbus-trail existe" { & $aws cloudtrail get-trail-status --name nimbus-trail --query IsLogging | Out-Null }
Check "CloudTrail registrando eventos" {
    $logging = & $aws cloudtrail get-trail-status --name nimbus-trail --query IsLogging --output text
    if ($logging -ne "true") { throw "El logging no esta activo ($logging)" }
    $events = & $aws cloudtrail lookup-events --max-results 5 --query "Events[].EventName" --output text
    if (-not ($events -join " ").Trim()) { throw "No hay eventos registrados" }
    $files = ""
    for ($i = 0; $i -lt 5; $i++) {
        $files = & $aws s3 ls "s3://nimbus-trail-lab07/AWSLogs/" --recursive
        if (($files -join " ").Trim()) { break }
        Start-Sleep -Seconds 2
    }
    if (-not (($files -join " ").Trim())) { throw "CloudTrail no entrego archivos de log al bucket" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
