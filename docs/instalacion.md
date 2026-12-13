---
tags:
  - project/aws-skill-constructor
  - docs/install
---
# Guía de instalación

Cómo dejar el laboratorio funcionando en otra máquina Windows, a mano o con el script de setup.

> [!info] Alcance y plataformas
> Probado en Windows 11 con Windows PowerShell 5.1, Docker Desktop y AWS CLI v2.
>
> | Plataforma | Estado |
> |---|---|
> | Windows 11 + Windows PowerShell 5.1 | Soportada y probada |
> | Windows 11 + PowerShell 7 | Pendiente de pruebas específicas (`pwsh` no está instalado en la máquina de referencia) |
> | Linux/macOS + PowerShell 7 | Experimental: los README de los labs usan sintaxis PowerShell y rutas de Windows |
> | Docker Engine sin Docker Desktop | Sujeto a pruebas |
>
> Obligatorios para los labs: Docker, AWS CLI v2 y un emulador. Opcionales: Ollama (tutor), registry local (caché de imágenes) y Git (clonar y versionar).

## Requisitos

| Pieza | Para qué | Cómo se obtiene |
|---|---|---|
| Windows con PowerShell 5.1 o superior | ejecutar los labs | sistema |
| Docker Desktop | emuladores y registry | docker.com |
| AWS CLI v2 | todos los labs | `winget install --id Amazon.AWSCLI -e` |
| Ollama (opcional) | tutor local | ollama.com, más `qwen3.5:4b` |
| Git (opcional) | versionar tus cambios | `winget install Git.Git` |

## Instalación automática

Desde la raíz del repositorio:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\setup-entorno.ps1
```

El script es idempotente y hace, en orden:

1. Comprueba Docker (con `-StartDocker` intenta arrancar Docker Desktop).
2. Localiza la AWS CLI (con `-InstallAwsCli` la instala por winget).
3. Prepara las imágenes de los emuladores: descarga Floci y construye AWS Emulator si faltan; si existe un registry local en `127.0.0.1:5000`, publica ahí las copias.
4. Crea `%USERPROFILE%\.aws\emulator\config.toml` con la telemetría apagada.
5. Prepara el tutor en Ollama (con `-SkipTutor` se omite).
6. Arranca los emuladores.

Después verifica:

```powershell
. .\scripts\use-aws-emulator.ps1
.\labs\00-setup\verify-lab00.ps1
```

## Instalación manual

1. Instala Docker Desktop y ábrelo hasta que `docker info` responda.
2. Instala la AWS CLI: `winget install --id Amazon.AWSCLI -e`, abre una terminal nueva y comprueba `aws --version`.
3. Descarga la imagen de Floci: `docker pull floci/floci:2.6.0`.
4. Construye el emulador oficial:

   ```powershell
   docker build -t aws-emulator:1.0.1214 -f .\scripts\emulator\Dockerfile .\scripts\emulator
   ```

   Fíjate en la versión real con `docker run --rm aws-emulator:1.0.1214 --version` y etiqueta esa versión: el Dockerfile usa el canal LTS, así que una reconstrucción futura puede traer otra. El script de setup lo verifica automáticamente con la versión de `scripts/emulador-version.ps1`.

5. Arranca los emuladores:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\start-emuladores.ps1
   ```

6. Prepara el tutor (opcional):

   ```powershell
   ollama pull qwen3.5:4b
   ollama create aws-tutor -f .\tutor\Modelfile
   ```

## Uso diario

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\scripts\start-emuladores.ps1
. .\scripts\use-aws-emulator.ps1
ollama run aws-tutor
# dentro del chat: iniciar
```

Al terminar: `.\scripts\stop-emuladores.ps1` (el estado de los emuladores es en memoria y se pierde).

## Verificación

- `.\labs\00-setup\verify-lab00.ps1` debe dar 4 PASS en una instalación nueva.
- Problemas al arrancar, registry o comillas de PowerShell: `docs/runbook-entorno.md`.

## Seguridad

- Los emuladores escuchan solo en `127.0.0.1` y usan credenciales dummy.
- La telemetría del emulador oficial queda apagada en la configuración que crea el script.
- Nunca uses claves reales de AWS en este laboratorio.
- El registry local es opcional: solo sirve para reutilizar imágenes entre proyectos de la misma máquina.

---

> Conexiones: [[AWS Skill constructor]] · [[PLAN]] · [[docs/runbook-entorno|Runbook del entorno]]
