# Arranca los emuladores locales (AWS Emulator oficial y Floci) si no estan corriendo.
# Uso: .\scripts\start-emuladores.ps1
$ErrorActionPreference = "Stop"

function Test-ContainerRunning([string]$name) {
    $running = docker ps --filter "name=^/$name$" --format "{{.Names}}"
    return [bool]$running
}

if (-not (Test-ContainerRunning "registry")) {
    throw "El registry local (127.0.0.1:5000) no está corriendo. Arráncalo antes: docker start registry"
}

if (-not (Test-ContainerRunning "aws-emulator")) {
    Write-Host "Arrancando AWS Emulator en 127.0.0.1:9297..."
    docker run -d --name aws-emulator --rm --memory=2g --memory-swap=2g `
        -p "127.0.0.1:9297:9297" -e EMULATOR_TELEMETRY=off `
        -v "$env:USERPROFILE\.aws\emulator:/home/emulator/.aws/emulator" `
        127.0.0.1:5000/aws-emulator:1.0.1111 -p 9297 | Out-Null
}

if (-not (Test-ContainerRunning "floci")) {
    Write-Host "Arrancando Floci en 127.0.0.1:4566..."
    docker run -d --name floci --rm `
        -p "127.0.0.1:4566:4566" `
        127.0.0.1:5000/floci:2.6.0 | Out-Null
}

Start-Sleep -Seconds 3
docker ps --filter "name=aws-emulator" --filter "name=floci" --format "table {{.Names}}\t{{.Image}}\t{{.Ports}}\t{{.Status}}"
Write-Host ""
Write-Host "Siguiente paso: carga un entorno con . .\scripts\use-aws-emulator.ps1 o . .\scripts\use-floci.ps1"
