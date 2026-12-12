# Guardia de la CLI: en esta sesion, `aws` solo puede hablar con emuladores locales.
# Se carga desde use-aws-emulator.ps1 y use-floci.ps1.

# Un override por servicio (AWS_ENDPOINT_URL_S3, ...) esquivaria el endpoint global.
Get-ChildItem Env: | Where-Object { $_.Name -like "AWS_ENDPOINT_URL_*" } | ForEach-Object { Remove-Item "Env:$($_.Name)" }

function global:aws {
    $permitidos = @("https://127.0.0.1:9297", "http://127.0.0.1:4566")
    if ($env:AWS_ENDPOINT_URL -notin $permitidos) {
        throw "Bloqueado: AWS_ENDPOINT_URL no apunta a un emulador local ($env:AWS_ENDPOINT_URL). Carga . .\scripts\use-aws-emulator.ps1 o . .\scripts\use-floci.ps1"
    }
    if ($args | Where-Object { $_ -eq "--endpoint-url" -or $_ -like "--endpoint-url=*" }) {
        throw "Bloqueado: no pases --endpoint-url; el entorno ya fija el endpoint local ($env:AWS_ENDPOINT_URL)."
    }
    $exe = "C:\Program Files\Amazon\AWSCLIV2\aws.exe"
    if (-not (Test-Path $exe)) {
        $cmd = Get-Command aws.exe -ErrorAction SilentlyContinue
        if ($cmd) { $exe = $cmd.Source }
    }
    if (-not $exe) { throw "AWS CLI no encontrada." }
    & $exe @args
}
