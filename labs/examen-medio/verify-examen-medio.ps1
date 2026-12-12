# Verificador del examen medio: reto practico de staging (4 comprobaciones, 12.5 puntos cada una).
# Uso: .\labs\examen-medio\verify-examen-medio.ps1  (con el entorno del emulador cargado)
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
        Write-Host "[PASS] $name (12.5 pts)"
        $script:ok++
    } catch {
        Write-Host "[FAIL] $name"
        ($_.Exception.Message -split "`n") | Where-Object { $_.Trim() } | ForEach-Object { Write-Host "       $($_.Trim())" }
        $script:fail++
    }
}

Check "Bucket nimbus-staging-examen con versionado" {
    $v = & $aws s3api get-bucket-versioning --bucket nimbus-staging-examen --query Status --output text
    if ($LASTEXITCODE -ne 0) { throw "El bucket no existe" }
    if ($v -ne "Enabled") { throw "El versionado no esta activo ($v)" }
}
Check "Tabla nimbus-staging-pedidos ACTIVE" {
    $s = & $aws dynamodb describe-table --table-name nimbus-staging-pedidos --query "Table.TableStatus" --output text
    if ($LASTEXITCODE -ne 0) { throw "La tabla no existe" }
    if ($s -ne "ACTIVE") { throw "Estado: $s" }
}
Check "Security group nimbus-staging-sg con 443 desde 10.0.0.0/16" {
    $sg = (& $aws ec2 describe-security-groups --group-names nimbus-staging-sg --output json | ConvertFrom-Json).SecurityGroups | Select-Object -First 1
    if ($LASTEXITCODE -ne 0 -or -not $sg) { throw "El security group no existe" }
    $perm = $sg.IpPermissions | Where-Object { $_.FromPort -eq 443 }
    if (-not $perm) { throw "No hay regla para el puerto 443" }
    if (-not (@($perm.IpRanges.CidrIp) -contains "10.0.0.0/16")) { throw "443 no esta restringido a 10.0.0.0/16" }
}
Check "Instancia EC2 con tag Entorno=staging y el SG del examen" {
    $instances = (& $aws ec2 describe-instances --output json | ConvertFrom-Json).Reservations.Instances
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron leer las instancias" }
    $staging = $instances | Where-Object { $_.Tags | Where-Object { $_.Key -eq "Entorno" -and $_.Value -eq "staging" } }
    if (-not $staging) { throw "No hay instancia con tag Entorno=staging" }
    $sgId = ((& $aws ec2 describe-security-groups --group-names nimbus-staging-sg --output json | ConvertFrom-Json).SecurityGroups | Select-Object -First 1).GroupId
    if (-not $sgId) { throw "No existe el security group nimbus-staging-sg" }
    if (-not ($staging.SecurityGroups.GroupId -contains $sgId)) { throw "La instancia staging no esta asociada a nimbus-staging-sg" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL (reto: $($script:ok * 12.5) / 50 puntos)"
exit $script:fail
