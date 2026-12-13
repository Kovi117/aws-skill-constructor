# Verificador del Lab 2: EC2 en ejecucion con tag, SG con HTTP y Lambda invocable.
# Uso: .\labs\02-computo\verify-lab02.ps1  (con el entorno del emulador cargado)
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

Check "Instancia en ejecucion con tag Project=Nimbus" {
    $instances = (& $aws ec2 describe-instances --output json | ConvertFrom-Json).Reservations.Instances
    if ($LASTEXITCODE -ne 0) { throw "No se pudo describir instancias" }
    $nimbus = $instances | Where-Object { $_.State.Name -eq "running" -and ($_.Tags | Where-Object { $_.Key -eq "Project" -and $_.Value -eq "Nimbus" }) }
    if (-not $nimbus) { throw "No hay instancia running con tag Project=Nimbus" }
}
Check "Instancia Nimbus asociada a nimbus-web-sg" {
    $instances = (& $aws ec2 describe-instances --output json | ConvertFrom-Json).Reservations.Instances
    $nimbus = $instances | Where-Object { $_.State.Name -eq "running" -and ($_.Tags | Where-Object { $_.Key -eq "Project" -and $_.Value -eq "Nimbus" }) }
    if (-not $nimbus) { throw "No hay instancia running con tag Project=Nimbus" }
    $sgId = ((& $aws ec2 describe-security-groups --group-names nimbus-web-sg --output json | ConvertFrom-Json).SecurityGroups | Select-Object -First 1).GroupId
    if (-not $sgId) { throw "No existe nimbus-web-sg" }
    if (-not ($nimbus.SecurityGroups.GroupId -contains $sgId)) { throw "La instancia Nimbus no usa nimbus-web-sg" }
}
Check "Security group nimbus-web-sg existe" { & $aws ec2 describe-security-groups --group-names nimbus-web-sg }
Check "Puerto 80 abierto en el security group" {
    $ports = & $aws ec2 describe-security-groups --group-names nimbus-web-sg --query "SecurityGroups[].IpPermissions[].FromPort" --output text
    if ($LASTEXITCODE -ne 0) { throw "No se pudo leer el security group" }
    if (($ports -join " ") -notmatch "80") { throw "El puerto 80 no esta abierto" }
}
Check "Funcion Lambda nimbus-hello existe" { & $aws lambda get-function --function-name nimbus-hello }
Check "Lambda invocada con exito" {
    $dir = "$env:TEMP\lab02-verify"
    New-Item -ItemType Directory -Force $dir | Out-Null
    '{}' | Set-Content "$dir\payload.json"
    & $aws lambda invoke --function-name nimbus-hello --payload "fileb://$($dir -replace '\\','/')/payload.json" "$dir\out.json" --cli-binary-format raw-in-base64-out | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "La invocacion fallo" }
    $body = Get-Content "$dir\out.json" -Raw
    if ($body -notmatch "hola desde lambda") { throw "La salida no contiene la respuesta esperada: $body" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
