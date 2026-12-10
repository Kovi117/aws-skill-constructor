# Detiene los emuladores locales. Los recursos en memoria se pierden.
# Uso: .\scripts\stop-emuladores.ps1
foreach ($name in @("aws-emulator", "floci")) {
    $running = docker ps --filter "name=^/$name$" --format "{{.Names}}"
    if ($running) {
        docker stop $name | Out-Null
        Write-Host "Detenido: $name"
    } else {
        Write-Host "No estaba corriendo: $name"
    }
}
Write-Host "Listo. Los contenedores son efimeros: desaparecen al detenerse."
