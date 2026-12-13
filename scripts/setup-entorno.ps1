# Prepara el entorno del curso en una maquina nueva. Es idempotente.
# Uso: .\scripts\setup-entorno.ps1 [-StartDocker] [-InstallAwsCli] [-SkipTutor]
param(
    [switch]$StartDocker,
    [switch]$InstallAwsCli,
    [switch]$SkipTutor
)
$ErrorActionPreference = "Stop"
$raiz = Split-Path $PSScriptRoot -Parent
. "$PSScriptRoot\emulador-version.ps1"

function Paso([string]$texto) { Write-Host ""; Write-Host "== $texto ==" }
function Test-Image([string]$ref) {
    $id = docker images -q $ref
    return [bool]$id
}
function Test-ContainerRunning([string]$name) {
    $running = docker ps --filter "name=^/$name$" --format "{{.Names}}"
    return [bool]$running
}

Paso "1/6 Docker"
docker info --format "{{.ServerVersion}}" 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0 -and $StartDocker) {
    $exe = Get-ChildItem "$env:LOCALAPPDATA\Programs\DockerDesktop" -Filter "Docker Desktop.exe" -Recurse -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
    if ($exe) { Start-Process $exe }
    for ($i = 0; $i -lt 60; $i++) {
        docker info --format "{{.ServerVersion}}" 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { break }
        Start-Sleep -Seconds 2
    }
}
docker info --format "{{.ServerVersion}}" 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Docker no esta corriendo. Abre Docker Desktop o repite con -StartDocker." }
Write-Host "OK: Docker $(docker info --format '{{.ServerVersion}}')"

Paso "2/6 AWS CLI v2"
$aws = "C:\Program Files\Amazon\AWSCLIV2\aws.exe"
if (-not (Test-Path $aws)) {
    $cmd = Get-Command aws -ErrorAction SilentlyContinue
    if ($cmd) { $aws = $cmd.Source }
}
if (-not $aws) {
    if ($InstallAwsCli) {
        winget install --id Amazon.AWSCLI --exact --silent --accept-package-agreements --accept-source-agreements
        $aws = "C:\Program Files\Amazon\AWSCLIV2\aws.exe"
    } else {
        throw "AWS CLI no encontrada. Instalala con: winget install --id Amazon.AWSCLI -e   (o repite con -InstallAwsCli)"
    }
}
if (-not (Test-Path $aws)) { throw "AWS CLI no encontrada tras la instalacion." }
Write-Host "OK: $aws"

Paso "3/6 Imagenes de los emuladores"
$regUp = Test-ContainerRunning "registry"
if (-not (Test-Image "127.0.0.1:5000/floci:2.6.0") -and -not (Test-Image "floci/floci:2.6.0")) {
    docker pull floci/floci:2.6.0
    if ($LASTEXITCODE -ne 0) { throw "No se pudo descargar Floci." }
}
if (-not (Test-Image "127.0.0.1:5000/aws-emulator:$EmulatorVersion") -and -not (Test-Image "aws-emulator:$EmulatorVersion")) {
    docker build -t "aws-emulator:$EmulatorVersion" -f "$PSScriptRoot\emulator\Dockerfile" "$PSScriptRoot\emulator"
    if ($LASTEXITCODE -ne 0) { throw "Fallo el build de AWS Emulator." }
}
# La etiqueta debe corresponder al contenido real: el RPM viene del canal LTS.
$version = (docker run --rm "aws-emulator:$EmulatorVersion" --version 2>&1 | Out-String)
if ($version -notmatch [regex]::Escape($EmulatorVersion)) { throw "La imagen aws-emulator no declara la version $EmulatorVersion`: $version" }
Write-Host "OK: aws-emulator verificado como $EmulatorVersion"
if ($regUp) {
    $pares = @(
        @("floci/floci:2.6.0", "127.0.0.1:5000/floci:2.6.0"),
        @("aws-emulator:$EmulatorVersion", "127.0.0.1:5000/aws-emulator:$EmulatorVersion")
    )
    foreach ($par in $pares) {
        if (-not (Test-Image $par[0])) { continue }
        $localId = docker images -q --no-trunc $par[0]
        $regId = docker images -q --no-trunc $par[1]
        if ($localId -ne $regId) {
            docker tag $par[0] $par[1]
            if ($LASTEXITCODE -ne 0) { throw "No se pudo etiquetar $($par[0])." }
            docker push $par[1]
            if ($LASTEXITCODE -ne 0) { throw "No se pudo publicar $($par[1]) en el registry." }
        }
    }
    Write-Host "OK: imagenes disponibles en el registry local"
} else {
    Write-Host "AVISO: registry local no disponible; se usaran las imagenes locales"
}

Paso "4/6 Configuracion del emulador (telemetria apagada)"
$cfgDir = "$env:USERPROFILE\.aws\emulator"
New-Item -ItemType Directory -Force $cfgDir | Out-Null
$cfg = Join-Path $cfgDir "config.toml"
if (-not (Test-Path $cfg)) { "[telemetry]`nenabled = false" | Set-Content $cfg }
Write-Host "OK: $cfg"

Paso "5/6 Tutor en Ollama"
if ($SkipTutor) {
    Write-Host "Omitido (-SkipTutor)"
} elseif (-not (Get-Command ollama -ErrorAction SilentlyContinue)) {
    Write-Warning "Ollama no esta instalado; el tutor queda pendiente (https://ollama.com)"
} else {
    $modelos = (ollama list 2>$null) -join " "
    if ($modelos -notmatch "qwen3.5:4b") {
        ollama pull qwen3.5:4b
        if ($LASTEXITCODE -ne 0) { throw "Fallo ollama pull qwen3.5:4b." }
    }
    $modelos = (ollama list 2>$null) -join " "
    if ($modelos -notmatch "aws-tutor") {
        ollama create aws-tutor -f "$raiz\tutor\Modelfile"
        if ($LASTEXITCODE -ne 0) { throw "Fallo ollama create aws-tutor." }
    }
    Write-Host "OK: tutor aws-tutor"
}

Paso "6/6 Arranque de emuladores"
& "$PSScriptRoot\start-emuladores.ps1"

Write-Host ""
Write-Host "Entorno listo. Carga un emulador con: . .\scripts\use-aws-emulator.ps1"
