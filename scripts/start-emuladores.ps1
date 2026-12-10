# Arranca los emuladores locales (AWS Emulator oficial y Floci) si no estan corriendo.
# Usa las imagenes del registry local si existen; si no, las imagenes locales.
# Uso: .\scripts\start-emuladores.ps1
$ErrorActionPreference = "Stop"

function Test-ContainerRunning([string]$name) {
    $running = docker ps --filter "name=^/$name$" --format "{{.Names}}"
    return [bool]$running
}
function Test-Image([string]$ref) {
    docker image inspect $ref *> $null
    return ($LASTEXITCODE -eq 0)
}
function Resolve-EmulatorImage([string]$registryRef, [string]$localRef) {
    if (Test-Image $registryRef) { return $registryRef }
    if (Test-Image $localRef) { return $localRef }
    throw "Falta la imagen $localRef. Ejecuta .\scripts\setup-entorno.ps1"
}

$awsEmuImg = Resolve-EmulatorImage "127.0.0.1:5000/aws-emulator:1.0.1111" "aws-emulator:1.0.1111"
$flociImg = Resolve-EmulatorImage "127.0.0.1:5000/floci:2.6.0" "floci/floci:2.6.0"

if (-not (Test-ContainerRunning "aws-emulator")) {
    Write-Host "Arrancando AWS Emulator en 127.0.0.1:9297 ($awsEmuImg)..."
    docker run -d --name aws-emulator --rm --memory=2g --memory-swap=2g `
        -p "127.0.0.1:9297:9297" -e EMULATOR_TELEMETRY=off `
        -v "$env:USERPROFILE\.aws\emulator:/home/emulator/.aws/emulator" `
        $awsEmuImg -p 9297 | Out-Null
}

if (-not (Test-ContainerRunning "floci")) {
    Write-Host "Arrancando Floci en 127.0.0.1:4566 ($flociImg)..."
    docker run -d --name floci --rm `
        -p "127.0.0.1:4566:4566" `
        $flociImg | Out-Null
}

Start-Sleep -Seconds 3
docker ps --filter "name=aws-emulator" --filter "name=floci" --format "table {{.Names}}\t{{.Image}}\t{{.Ports}}\t{{.Status}}"
Write-Host ""
Write-Host "Siguiente paso: carga un entorno con . .\scripts\use-aws-emulator.ps1 o . .\scripts\use-floci.ps1"
