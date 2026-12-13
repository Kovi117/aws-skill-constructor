# Verificador del Lab 3: VPC, subredes, IGW, tabla de rutas y SG de la base de datos.
# Uso: .\labs\03-redes\verify-lab03.ps1  (con el entorno del emulador cargado)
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

# Estado base: la VPC del estudiante se identifica por su CIDR.
$vpc = ""
try {
    $vpc = ((& $aws ec2 describe-vpcs --output json | ConvertFrom-Json).Vpcs |
        Where-Object { $_.CidrBlock -eq "10.0.0.0/16" } | Select-Object -First 1).VpcId
} catch { $vpc = "" }
if (-not $vpc) { $vpc = "" }

Check "VPC 10.0.0.0/16 existe" {
    if (-not $vpc) { throw "No hay ninguna VPC con CIDR 10.0.0.0/16" }
}
Check "Subred publica 10.0.1.0/24 en la VPC" {
    $subnets = (& $aws ec2 describe-subnets --output json | ConvertFrom-Json).Subnets
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron describir las subredes" }
    if (-not ($subnets | Where-Object { $_.VpcId -eq $vpc -and $_.CidrBlock -eq "10.0.1.0/24" })) { throw "Falta la subred 10.0.1.0/24" }
}
Check "Subred privada sin ruta a internet" {
    $subnets = (& $aws ec2 describe-subnets --output json | ConvertFrom-Json).Subnets
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron describir las subredes" }
    $priv = $subnets | Where-Object { $_.VpcId -eq $vpc -and $_.CidrBlock -eq "10.0.2.0/24" } | Select-Object -First 1
    if (-not $priv) { throw "Falta la subred 10.0.2.0/24" }
    $rts = (& $aws ec2 describe-route-tables --output json | ConvertFrom-Json).RouteTables | Where-Object { $_.VpcId -eq $vpc }
    $asociadas = $rts | Where-Object { $_.Associations.SubnetId -contains $priv.SubnetId }
    if (-not $asociadas) { throw "La subred privada no tiene una tabla de rutas propia asociada" }
    foreach ($t in $asociadas) {
        if ($t.Routes | Where-Object { $_.DestinationCidrBlock -eq "0.0.0.0/0" }) { throw "La tabla de la subred privada tiene ruta de salida 0.0.0.0/0" }
    }
}
Check "Internet Gateway adjunto a la VPC" {
    $igws = (& $aws ec2 describe-internet-gateways --output json | ConvertFrom-Json).InternetGateways
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron describir los internet gateways" }
    $attached = $igws | Where-Object { $_.Attachments.VpcId -contains $vpc }
    if (-not $attached) { throw "Ningun IGW esta adjunto a $vpc" }
}
Check "Tabla de rutas 0.0.0.0/0 al IGW asociada a la subred publica" {
    $pub = ((& $aws ec2 describe-subnets --output json | ConvertFrom-Json).Subnets |
        Where-Object { $_.VpcId -eq $vpc -and $_.CidrBlock -eq "10.0.1.0/24" } | Select-Object -First 1).SubnetId
    if (-not $pub) { throw "No existe la subred publica" }
    $rts = (& $aws ec2 describe-route-tables --output json | ConvertFrom-Json).RouteTables | Where-Object { $_.VpcId -eq $vpc }
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron describir las tablas de rutas" }
    $withRoute = $rts | Where-Object { $_.Routes | Where-Object { $_.DestinationCidrBlock -eq "0.0.0.0/0" -and $_.GatewayId -like "igw-*" } }
    if (-not $withRoute) { throw "No hay tabla de rutas con 0.0.0.0/0 hacia un IGW" }
    if (-not ($withRoute.Associations.SubnetId -contains $pub)) { throw "La tabla de rutas no esta asociada a la subred publica" }
}
Check "Security group nimbus-db-sg restringe 5432 a la subred publica" {
    $sg = (& $aws ec2 describe-security-groups --output json | ConvertFrom-Json).SecurityGroups | Where-Object { $_.GroupName -eq "nimbus-db-sg" } | Select-Object -First 1
    if ($LASTEXITCODE -ne 0 -or -not $sg) { throw "No existe el security group nimbus-db-sg" }
    $perm = $sg.IpPermissions | Where-Object { $_.FromPort -eq 5432 -and $_.ToPort -eq 5432 }
    if (-not $perm) { throw "No hay regla para el puerto 5432" }
    $cidrs = @($perm.IpRanges.CidrIp)
    if ($cidrs -contains "0.0.0.0/0") { throw "5432 esta abierto a todo internet (0.0.0.0/0)" }
    if (-not ($cidrs -contains "10.0.1.0/24")) { throw "5432 no esta permitido desde 10.0.1.0/24" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
