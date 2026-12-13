Describe "Estructura del repositorio" {
    It "El validador de estructura pasa" {
        $raiz = Split-Path $PSScriptRoot -Parent
        & (Join-Path $raiz "scripts\validar-estructura.ps1") | Out-Null
        $LASTEXITCODE | Should -Be 0
    }
}

Describe "Version del emulador" {
    It "Esta definida en formato semver" {
        $raiz = Split-Path $PSScriptRoot -Parent
        . (Join-Path $raiz "scripts\emulador-version.ps1")
        $EmulatorVersion | Should -Match '^\d+\.\d+\.\d+$'
    }
}

Describe "Preflight de seguridad" {
    It "Bloquea sin AWS_ENDPOINT_URL" {
        $raiz = Split-Path $PSScriptRoot -Parent
        $previo = $env:AWS_ENDPOINT_URL
        try {
            Remove-Item Env:AWS_ENDPOINT_URL -ErrorAction SilentlyContinue
            & (Join-Path $raiz "scripts\assert-entorno-local.ps1") | Out-Null
            $LASTEXITCODE | Should -Be 1
        } finally {
            $env:AWS_ENDPOINT_URL = $previo
        }
    }
    It "Bloquea un endpoint que no es local" {
        $raiz = Split-Path $PSScriptRoot -Parent
        $previo = $env:AWS_ENDPOINT_URL
        $regionPrevia = $env:AWS_DEFAULT_REGION
        try {
            $env:AWS_ENDPOINT_URL = "https://aws.amazon.com"
            $env:AWS_DEFAULT_REGION = "us-east-1"
            & (Join-Path $raiz "scripts\assert-entorno-local.ps1") | Out-Null
            $LASTEXITCODE | Should -Be 1
        } finally {
            $env:AWS_ENDPOINT_URL = $previo
            $env:AWS_DEFAULT_REGION = $regionPrevia
        }
    }
}
