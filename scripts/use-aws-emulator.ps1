# Entorno para el AWS Emulator oficial (https://127.0.0.1:9297).
# Uso: . .\scripts\use-aws-emulator.ps1
$base = Join-Path $env:USERPROFILE ".aws\emulator\9297"
if (-not (Test-Path $base)) { throw "El emulador no ha arrancado nunca: falta $base. Inicia aws-emulator primero." }

$creds = Get-Content (Join-Path $base "emulator_credentials")
$access = [regex]::Match($creds, 'aws_access_key_id\s*=\s*(\S+)').Groups[1].Value
$secret = [regex]::Match($creds, 'aws_secret_access_key\s*=\s*(\S+)').Groups[1].Value
if (-not $access -or -not $secret) { throw "No pude leer las credenciales del emulador en $base." }

$env:AWS_ACCESS_KEY_ID = $access
$env:AWS_SECRET_ACCESS_KEY = $secret
$env:AWS_DEFAULT_REGION = "us-east-1"
$env:AWS_ENDPOINT_URL = "https://127.0.0.1:9297"
$env:AWS_CA_BUNDLE = Join-Path $base "ca.pem"
$env:AWS_PAGER = ""

Write-Host "Entorno AWS Emulator activo: $env:AWS_ENDPOINT_URL (region $env:AWS_DEFAULT_REGION)"
. "$PSScriptRoot\aws-guard.ps1"
