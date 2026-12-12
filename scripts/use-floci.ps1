# Entorno para Floci (http://127.0.0.1:4566).
# Uso: . .\scripts\use-floci.ps1
$env:AWS_ACCESS_KEY_ID = "test"
$env:AWS_SECRET_ACCESS_KEY = "test"
$env:AWS_DEFAULT_REGION = "us-east-1"
$env:AWS_ENDPOINT_URL = "http://127.0.0.1:4566"
Remove-Item Env:AWS_CA_BUNDLE -ErrorAction SilentlyContinue
$env:AWS_PAGER = ""

Write-Host "Entorno Floci activo: $env:AWS_ENDPOINT_URL (region $env:AWS_DEFAULT_REGION)"
. "$PSScriptRoot\aws-guard.ps1"
