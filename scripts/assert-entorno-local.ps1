# Falla si el entorno de la sesion no apunta a un emulador local permitido.
# Uso: & .\scripts\assert-entorno-local.ps1   (exit 0 = seguro, exit 1 = bloqueado)
$permitidos = @("https://127.0.0.1:9297", "http://127.0.0.1:4566")
$endpoint = $env:AWS_ENDPOINT_URL
if (-not $endpoint) {
    Write-Host "[BLOQUEADO] Sin AWS_ENDPOINT_URL. Carga . .\scripts\use-aws-emulator.ps1 o . .\scripts\use-floci.ps1"
    exit 1
}
if ($permitidos -notcontains $endpoint.TrimEnd('/')) {
    Write-Host "[BLOQUEADO] Endpoint no permitido: $endpoint. Solo se aceptan emuladores locales: $($permitidos -join ', ')"
    exit 1
}
if (-not $env:AWS_DEFAULT_REGION) {
    Write-Host "[BLOQUEADO] Sin region de laboratorio (AWS_DEFAULT_REGION)."
    exit 1
}
$aws = "C:\Program Files\Amazon\AWSCLIV2\aws.exe"
if (-not (Test-Path $aws)) {
    $cmd = Get-Command aws.exe -ErrorAction SilentlyContinue
    if (-not $cmd) { Write-Host "[BLOQUEADO] AWS CLI no encontrada."; exit 1 }
    $aws = $cmd.Source
}
& $aws sts get-caller-identity 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host "[BLOQUEADO] El emulador no responde a STS en $endpoint."
    exit 1
}
Write-Host "[OK] Entorno local permitido: $endpoint"
exit 0
