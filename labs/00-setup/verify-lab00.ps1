# Verificador del Lab 0: comprueba que la estacion de trabajo esta lista.
# Uso: .\labs\00-setup\verify-lab00.ps1  (con los emuladores arrancados)
$ErrorActionPreference = "Continue"

$aws = "C:\Program Files\Amazon\AWSCLIV2\aws.exe"
if (-not (Test-Path $aws)) {
    $cmd = Get-Command aws -ErrorAction SilentlyContinue
    if ($cmd) { $aws = $cmd.Source } else { Write-Host "[FAIL] AWS CLI no encontrada"; exit 1 }
}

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

$scripts = Join-Path (Split-Path $PSScriptRoot -Parent | Split-Path -Parent) "scripts"

. (Join-Path $scripts "use-aws-emulator.ps1")
Check "AWS Emulator: STS responde" { & $aws sts get-caller-identity }
Check "AWS Emulator: S3 operativo (crear, listar, borrar)" {
    & $aws s3 mb s3://nimbus-lab00-check
    if ($LASTEXITCODE -ne 0) { throw "Fallo al crear el bucket" }
    try {
        & $aws s3 ls
        if ($LASTEXITCODE -ne 0) { throw "Fallo al listar los buckets" }
    } finally {
        & $aws s3 rb s3://nimbus-lab00-check --force | Out-Null
    }
    if ($LASTEXITCODE -ne 0) { throw "Fallo al borrar el bucket" }
}

. (Join-Path $scripts "use-floci.ps1")
Check "Floci: STS responde" { & $aws sts get-caller-identity }
Check "Floci: S3 operativo (crear, listar, borrar)" {
    & $aws s3 mb s3://nimbus-lab00-check-floci
    if ($LASTEXITCODE -ne 0) { throw "Fallo al crear el bucket" }
    try {
        & $aws s3 ls
        if ($LASTEXITCODE -ne 0) { throw "Fallo al listar los buckets" }
    } finally {
        & $aws s3 rb s3://nimbus-lab00-check-floci --force | Out-Null
    }
    if ($LASTEXITCODE -ne 0) { throw "Fallo al borrar el bucket" }
}

Write-Host ""
Write-Host "Resultado: $script:ok PASS, $script:fail FAIL"
exit $script:fail
