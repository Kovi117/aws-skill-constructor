# Verificador del Lab 1: comprueba identidades, politica minima y bucket.
# Uso: .\labs\01-fundaciones\verify-lab01.ps1  (con el entorno del emulador cargado)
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

$bucket = "nimbus-shared-lab01"
$account = & $aws sts get-caller-identity --query Account --output text
$policyArn = "arn:aws:iam::${account}:policy/nimbus-s3-read"

Check "Bucket S3 existe" { & $aws s3api head-bucket --bucket $bucket }
Check "Usuario nimbus-analyst existe" { & $aws iam get-user --user-name nimbus-analyst }
Check "Grupo nimbus-readers existe" { & $aws iam get-group --group-name nimbus-readers }
Check "Analista pertenece al grupo" {
    $groups = & $aws iam list-groups-for-user --user-name nimbus-analyst --query "Groups[].GroupName" --output text
    if ($LASTEXITCODE -ne 0) { throw "No se pudo listar los grupos del usuario" }
    if ($groups -notmatch "nimbus-readers") { throw "nimbus-analyst no esta en nimbus-readers" }
}
Check "Politica nimbus-s3-read existe" { & $aws iam get-policy --policy-arn $policyArn }
Check "Politica adjunta al grupo con alcance limitado" {
    $attached = & $aws iam list-attached-group-policies --group-name nimbus-readers --query "AttachedPolicies[].PolicyName" --output text
    if ($LASTEXITCODE -ne 0) { throw "No se pudo listar las politicas del grupo" }
    if ($attached -notmatch "nimbus-s3-read") { throw "nimbus-s3-read no esta adjunta al grupo" }
    $doc = & $aws iam get-policy-version --policy-arn $policyArn --version-id v1 --query "PolicyVersion.Document" --output json | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) { throw "No se pudo leer el documento de la politica" }
    $actions = @($doc.Statement | ForEach-Object { $_.Action }) | ForEach-Object { $_ }
    foreach ($a in $actions) { if ($a -notin @("s3:GetObject", "s3:ListBucket")) { throw "Accion no permitida en el lab: $a" } }
    $resources = @($doc.Statement | ForEach-Object { $_.Resource }) | ForEach-Object { $_ }
    if ($resources -contains "*") { throw "Resource '*' es demasiado amplio" }
    if (-not ($resources -match "nimbus-shared-lab01")) { throw "La politica no esta acotada al bucket del lab" }
}
Check "Rol nimbus-app-role confia en Lambda" {
    $trust = (& $aws iam get-role --role-name nimbus-app-role --query Role.AssumeRolePolicyDocument --output json) -join "`n"
    if ($LASTEXITCODE -ne 0) { throw "El rol no existe" }
    if ($trust -notmatch "lambda.amazonaws.com") { throw "La trust policy no menciona lambda.amazonaws.com" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
