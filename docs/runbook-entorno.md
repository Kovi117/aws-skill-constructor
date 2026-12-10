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

---

> Conexiones: [[AWS Skill constructor]] · [[PLAN]] · [[AGENTS]]
