# Verificador del Lab 4: configuracion avanzada de S3.
# Uso: .\labs\04-almacenamiento\verify-lab04.ps1  (con el entorno del emulador cargado)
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

$bucket = "nimbus-reports-lab04"

Check "Bucket existe" { & $aws s3api head-bucket --bucket $bucket }
Check "Versionado activo" {
    $v = (& $aws s3api get-bucket-versioning --bucket $bucket --output json | ConvertFrom-Json).Status
    if ($LASTEXITCODE -ne 0) { throw "No se pudo leer el versionado" }
    if ($v -ne "Enabled") { throw "El versionado no esta activo (Status: $v)" }
}
Check "Al menos dos versiones del reporte" {
    $versions = (& $aws s3api list-object-versions --bucket $bucket --output json | ConvertFrom-Json).Versions
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron listar las versiones" }
    $count = @($versions | Where-Object { $_.Key -eq "reportes/mensual.txt" }).Count
    if ($count -lt 2) { throw "Solo hay $count version(es) de reportes/mensual.txt" }
}
Check "Ciclo de vida con expiracion a 30 dias en reportes/" {
    $rules = (& $aws s3api get-bucket-lifecycle-configuration --bucket $bucket --output json | ConvertFrom-Json).Rules
    if ($LASTEXITCODE -ne 0) { throw "No hay configuracion de ciclo de vida" }
    $rule = $rules | Where-Object { $_.ID -eq "expirar-reportes" }
    if (-not $rule) { throw "Falta la regla expirar-reportes" }
    if ($rule.Expiration.Days -ne 30) { throw "La expiracion no es de 30 dias" }
    if ($rule.NoncurrentVersionExpiration.NoncurrentDays -ne 7) { throw "Falta NoncurrentVersionExpiration de 7 dias para versiones no actuales" }
    if ($rule.Filter.Prefix -ne "reportes/") { throw "La regla no filtra por reportes/" }
}
Check "Cifrado por defecto AES256" {
    $enc = (& $aws s3api get-bucket-encryption --bucket $bucket --output json | ConvertFrom-Json).ServerSideEncryptionConfiguration
    if ($LASTEXITCODE -ne 0) { throw "No hay cifrado configurado" }
    $alg = $enc.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm
    if ($alg -ne "AES256") { throw "El algoritmo es $alg, se esperaba AES256" }
}
Check "Public access block con los cuatro valores del lab" {
    $pab = (& $aws s3api get-public-access-block --bucket $bucket --output json | ConvertFrom-Json).PublicAccessBlockConfiguration
    if ($LASTEXITCODE -ne 0) { throw "No hay public access block" }
    if ($pab.BlockPublicAcls -ne $true) { throw "BlockPublicAcls deberia ser true" }
    if ($pab.IgnorePublicAcls -ne $true) { throw "IgnorePublicAcls deberia ser true" }
    if ($pab.BlockPublicPolicy -ne $false) { throw "BlockPublicPolicy deberia ser false para permitir la politica del lab" }
    if ($pab.RestrictPublicBuckets -ne $false) { throw "RestrictPublicBuckets deberia ser false para permitir la politica del lab" }
}
Check "Politica de bucket acotada al sitio y a reportes" {
    $raw = & $aws s3api get-bucket-policy --bucket $bucket --query Policy --output text
    if ($LASTEXITCODE -ne 0) { throw "No hay politica de bucket" }
    $policy = $raw | ConvertFrom-Json
    $actions = @($policy.Statement | ForEach-Object { $_.Action }) | ForEach-Object { $_ }
    if ($actions -match "\*") { throw "La politica permite acciones comodin" }
    if (-not ($actions -contains "s3:GetObject")) { throw "La politica no permite s3:GetObject" }
    $resources = @($policy.Statement | ForEach-Object { $_.Resource }) | ForEach-Object { $_ }
    if ($resources -contains "*") { throw "La politica permite Resource '*' (demasiado amplia)" }
    if (-not ($resources -match "reportes/\*")) { throw "La politica no cubre reportes/*" }
    if (-not ($resources -match "index\.html")) { throw "La politica no cubre index.html" }
    if (-not ($resources -match "error\.html")) { throw "La politica no cubre error.html" }
}
Check "Sitio estatico con index.html" {
    $site = & $aws s3api get-bucket-website --bucket $bucket --output json | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) { throw "No hay configuracion de sitio web" }
    if ($site.IndexDocument.Suffix -ne "index.html") { throw "IndexDocument no es index.html" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
