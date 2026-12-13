---
tags:
  - project/aws-skill-constructor
  - docs/runbook
---
# Runbook del entorno de laboratorio

Cómo arrancar, parar y reparar el entorno local (emuladores, registry y CLI) en esta máquina Windows.

> [!info] Piezas
> - Registry local: `127.0.0.1:5000` (imágenes `aws-emulator`, `floci`, `mempalace`, `omniroute`).
> - AWS Emulator oficial: `https://127.0.0.1:9297` (principal; ejecuta Lambda, evalúa IAM y alarmas).
> - Floci: `http://127.0.0.1:4566` (respaldo; más servicios y data plane).
> - AWS CLI v2: `C:\Program Files\Amazon\AWSCLIV2\aws.exe`.

## Arranque y parada

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\scripts\start-emuladores.ps1
. .\scripts\use-aws-emulator.ps1
aws sts get-caller-identity
```

Para usar Floci en la misma sesión: `. .\scripts\use-floci.ps1`.

Para parar:

```powershell
.\scripts\stop-emuladores.ps1
```

> [!warning] Estado en memoria
> Los recursos de los emuladores viven en memoria: al parar o reiniciar los contenedores se pierden. Las credenciales del emulador oficial persisten en `%USERPROFILE%\.aws\emulator`.

## Problemas comunes

| Síntoma | Causa | Arreglo |
|---|---|---|
| `running scripts is disabled` | Política de ejecución Restricted | `Set-ExecutionPolicy -Scope Process Bypass -Force` en la sesión |
| `aws no se reconoce` | PATH de la terminal desactualizado tras instalar la CLI | Abrir una terminal nueva |
| `failed to connect to the docker API` | Docker Desktop cerrado | Abrir Docker Desktop (`%LOCALAPPDATA%\Programs\DockerDesktop\Docker Desktop.exe`) y esperar al motor |
| `pull access denied` o imagen no encontrada | Registry local parado | `docker start registry` |
| El emulador responde pero los recursos desaparecieron | Reinicio del contenedor (estado en memoria) | Volver a ejecutar el lab |
| `Could not connect to the endpoint URL` | Emulador caído | `.\scripts\start-emuladores.ps1` |
| Comillas rotas en JSON | PowerShell 5.1 altera comillas al pasar argumentos | Usar `file://` para JSON (patrón de todos los labs) |

## Verificaciones rápidas

```powershell
docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Ports}}\t{{.Status}}"
docker images
(Invoke-WebRequest http://127.0.0.1:5000/v2/_catalog -UseBasicParsing).Content
```

## Limpieza

```powershell
docker stop floci aws-emulator
Remove-Item -Recurse -Force "$env:USERPROFILE\.aws\emulator"   # solo si no lo vas a usar más
```

## API de progreso

```powershell
python app\api\server.py        # escucha en 127.0.0.1:8765
# en otra terminal:
Invoke-RestMethod http://127.0.0.1:8765/api/course
```

- Interfaz: http://127.0.0.1:8765
- Base: `app\api\progreso.db` (SQLite). Bórrala para reiniciar el progreso.
- Se detiene con Ctrl+C en su terminal.
- Solo escucha en loopback y no ejecuta comandos: registra estado, notas y evidencias.

## Recolección de basura del registry

El registry guarda capas direccionadas por contenido (un blob por contenido, compartido entre imágenes) y los manifiestos y etiquetas que las referencian. Borrar una etiqueta con la API (`DELETE /v2/<repo>/manifests/<digest>`, con `REGISTRY_STORAGE_DELETE_ENABLED=true`) solo elimina la referencia: los blobs quedan huérfanos y siguen ocupando espacio.

La recolección (`registry garbage-collect`) recorre los manifiestos vivos y elimina los blobs sin referencia. Reglas:

- Ejecútala con el registry parado: si un push coincide con la limpieza, puede borrar capas recién subidas.
- Es irreversible: lo borrado no se recupera.
- A veces hace falta una segunda pasada: la primera borra el manifiesto y la segunda las capas que solo él referenciaba.

Procedimiento usado el 2026-12-13 (volumen `registry_registry-data`):

```powershell
# 1. Borra el manifiesto de la etiqueta que sobra
$headers = @{ Accept = "application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.docker.distribution.manifest.v2+json" }
$digest = (Invoke-WebRequest "http://127.0.0.1:5000/v2/aws-emulator/manifests/1.0.1111" -Method Head -Headers $headers -UseBasicParsing).Headers["Docker-Content-Digest"]
Invoke-WebRequest "http://127.0.0.1:5000/v2/aws-emulator/manifests/$digest" -Method Delete -UseBasicParsing

# 2. Recolecta con el registry parado
docker stop registry
docker run --rm -v registry_registry-data:/var/lib/registry registry:2 garbage-collect /etc/docker/registry/config.yml
docker start registry
```

---

> Conexiones: [[AWS Skill constructor]] · [[PLAN]] · [[AGENTS]]
