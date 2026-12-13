# Arranca los emuladores locales (AWS Emulator oficial y Floci) si no estan corriendo.
# Usa las imagenes del registry local si existen; si no, las imagenes locales.
# Uso: .\scripts\start-emuladores.ps1
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\emulador-version.ps1"

function Test-ContainerRunning([string]$name) {
    $running = docker ps --filter "name=^/$name$" --format "{{.Names}}"
    return [bool]$running
}
function Test-Image([string]$ref) {
    $id = docker images -q $ref
    return [bool]$id
}
function Resolve-EmulatorImage([string]$registryRef, [string]$localRef) {
    if (Test-Image $registryRef) { return $registryRef }
    if (Test-Image $localRef) { return $localRef }
    throw "Falta la imagen $localRef. Ejecuta .\scripts\setup-entorno.ps1"
}
function Wait-EmulatorReady([string]$endpoint) {
    $aws = "C:\Program Files\Amazon\AWSCLIV2\aws.exe"
    if (-not (Test-Path $aws)) {
        $c = Get-Command aws.exe -ErrorAction SilentlyContinue
        if ($c) { $aws = $c.Source }
    }
    if (-not $aws) { Write-Warning "AWS CLI no encontrada: no puedo verificar STS."; return $false }
    $deadline = (Get-Date).AddSeconds(60)
    while ((Get-Date) -lt $deadline) {
        if ($endpoint -match "9297") {
            $credsPath = "$env:USERPROFILE\.aws\emulator\9297\emulator_credentials"
            if (-not (Test-Path $credsPath)) { Start-Sleep -Seconds 1; continue }
            $creds = Get-Content $credsPath
            $env:AWS_ACCESS_KEY_ID = [regex]::Match($creds, 'aws_access_key_id\s*=\s*(\S+)').Groups[1].Value
            $env:AWS_SECRET_ACCESS_KEY = [regex]::Match($creds, 'aws_secret_access_key\s*=\s*(\S+)').Groups[1].Value
            $env:AWS_CA_BUNDLE = "$env:USERPROFILE\.aws\emulator\9297\ca.pem"
        } else {
            $env:AWS_ACCESS_KEY_ID = "test"
            $env:AWS_SECRET_ACCESS_KEY = "test"
            Remove-Item Env:AWS_CA_BUNDLE -ErrorAction SilentlyContinue
        }
        $env:AWS_DEFAULT_REGION = "us-east-1"
        $env:AWS_ENDPOINT_URL = $endpoint
        & $aws sts get-caller-identity 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
        Start-Sleep -Seconds 1
    }
    return $false
}

$awsEmuImg = Resolve-EmulatorImage "127.0.0.1:5000/aws-emulator:$EmulatorVersion" "aws-emulator:$EmulatorVersion"
$flociImg = Resolve-EmulatorImage "127.0.0.1:5000/floci:2.6.0" "floci/floci:2.6.0"

if (-not (Test-ContainerRunning "aws-emulator")) {
    Write-Host "Arrancando AWS Emulator en 127.0.0.1:9297 ($awsEmuImg)..."
    docker run -d --name aws-emulator --rm --memory=2g --memory-swap=2g `
        -p "127.0.0.1:9297:9297" -e EMULATOR_TELEMETRY=off `
        -v "$env:USERPROFILE\.aws\emulator:/home/emulator/.aws/emulator" `
        $awsEmuImg -p 9297 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Docker no pudo arrancar aws-emulator." }
}

if (-not (Test-ContainerRunning "floci")) {
    Write-Host "Arrancando Floci en 127.0.0.1:4566 ($flociImg)..."
    docker run -d --name floci --rm `
        -p "127.0.0.1:4566:4566" `
        $flociImg | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Docker no pudo arrancar floci." }
}

# Readiness real: STS debe responder en ambos endpoints (no un sleep fijo).
$prev = @{
    id = $env:AWS_ACCESS_KEY_ID; secret = $env:AWS_SECRET_ACCESS_KEY
    ep = $env:AWS_ENDPOINT_URL; ca = $env:AWS_CA_BUNDLE; region = $env:AWS_DEFAULT_REGION
}
try {
    $okAws = Wait-EmulatorReady "https://127.0.0.1:9297"
    $okFloci = Wait-EmulatorReady "http://127.0.0.1:4566"
} finally {
    $env:AWS_ACCESS_KEY_ID = $prev.id
    $env:AWS_SECRET_ACCESS_KEY = $prev.secret
    $env:AWS_ENDPOINT_URL = $prev.ep
    $env:AWS_CA_BUNDLE = $prev.ca
    $env:AWS_DEFAULT_REGION = $prev.region
}

docker ps --filter "name=aws-emulator" --filter "name=floci" --format "table {{.Names}}\t{{.Image}}\t{{.Ports}}\t{{.Status}}"
if (-not $okAws -or -not $okFloci) { throw "Algun emulador no respondio a STS en 60 s (aws=$okAws, floci=$okFloci)." }
Write-Host ""
Write-Host "Emuladores listos (STS responde en ambos)."
Write-Host "Siguiente paso: . .\scripts\use-aws-emulator.ps1 o . .\scripts\use-floci.ps1"
