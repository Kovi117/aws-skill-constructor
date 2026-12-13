---
tags:
  - project/aws-skill-constructor
  - docs/index
---
# AWS Skill Constructor

Laboratorio práctico del curso **AWS Cloud Practitioner Essentials** (AWS Skill Builder, 13 módulos), con tutor local de AWS, emuladores de AWS en tu máquina y evaluación objetiva por rúbrica.

Estado (2026-12-09): ruta completa con 10 labs, examen medio, capstone, artefacto interactivo en `artifact/index.html` y tutor con calificación final integrada.

## Requisitos

- Windows 10/11 con PowerShell 5.1 o superior.
- Docker Desktop en marcha (los emuladores corren en contenedores).
- AWS CLI v2 (`aws --version`). Instalada con winget: `winget install --id Amazon.AWSCLI -e`.
- Ollama con el modelo del tutor: `ollama create aws-tutor -f tutor/Modelfile` (requiere `qwen3.5:4b` descargado).
- Registry local de imágenes en `127.0.0.1:5000` (opcional, caché local) con `aws-emulator:1.0.1214` y `floci:2.6.0`.
- Git (para versionar el proyecto).

## Estructura

```
AWS Skill constructor\
  AGENTS.md  PLAN.md  SECURITY_BASELINE.md  README.md
  tutor\        Modelfile del tutor AWS (Ollama)
  labs\         00-setup\, 01-fundaciones\, ...
  scripts\      arranque de emuladores, entornos y verificadores
  artifact\     cuaderno interactivo (index.html) y diagramas HTML
  docs\         runbook del entorno y guía de instalación
```

## Uso rápido

Instalación desde cero: `docs/instalacion.md` o el script `.\scripts\setup-entorno.ps1` (idempotente).

1. Arranca los emuladores:

   ```powershell
   .\scripts\start-emuladores.ps1
   ```

2. Carga el entorno del emulador oficial (o el de Floci):

   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass -Force
   . .\scripts\use-aws-emulator.ps1   # https://127.0.0.1:9297
   # . .\scripts\use-floci.ps1        # http://127.0.0.1:4566
   ```

3. Comprueba que la CLI responde:

   ```powershell
   aws sts get-caller-identity
   ```

4. Abre el tutor y empieza el curso:

   ```powershell
   ollama run aws-tutor
   # dentro: iniciar
   ```

## Laboratorios

| Lab | Tema | Módulos del curso |
|---|---|---|
| [Lab 0](labs/00-setup/README.md) | Preparar la estación de trabajo | Introducción |
| [Lab 1](labs/01-fundaciones/README.md) | IAM, regiones y S3 básico | 1 y 4 |
| [Lab 2](labs/02-computo/README.md) | Cómputo: EC2 vs Lambda | 2 y 3 |
| [Lab 3](labs/03-redes/README.md) | Redes: VPC, subredes y security groups | 5 |
| [Lab 4](labs/04-almacenamiento/README.md) | S3 avanzado: versionado, lifecycle, cifrado y política | 6 |
| [Lab 5](labs/05-bases-de-datos/README.md) | Bases de datos: DynamoDB y RDS | 7 |
| [Lab 6](labs/06-analitica/README.md) | Analítica: S3 + Glue + Athena | 8 |
| [Lab 7](labs/07-seguridad/README.md) | Seguridad: IAM fino, KMS y CloudTrail | 9 |
| [Lab 8](labs/08-operacion/README.md) | Monitoreo: CloudWatch, SNS y SQS | 10 |
| [Lab 9](labs/09-costos/README.md) | Costos y migración: estimación y 7 Rs | 11 y 12 |
| [Examen medio](labs/examen-medio/README.md) | 10 preguntas + reto práctico de staging | 1 a 7 |
| [Capstone](labs/capstone/README.md) | Mini app event-driven + informe Well-Architected | 13 |

Cada lab incluye objetivo, escenario, pasos con comandos exactos, entregable, rúbrica y un script verificador (`verify-labXX.ps1`). El tutor corrige con la evidencia que le pegues.

## Progreso local (API + SQLite)

El manifiesto del curso está en `course/course.json`: fuente única de labs, módulos del curso, verificadores y pesos de nota. Una API local mínima en Python (solo biblioteca estándar) guarda progreso, intentos y preferencias en SQLite:

```powershell
python app\api\server.py
# abre http://127.0.0.1:8765
```

- `GET /api/course`, `/api/progress`, `/api/history`, `/api/export`, `/api/prefs`.
- `POST /api/progress` con `{lab_id, estado, nota, evidencia}` y `POST /api/prefs` con `{clave, valor}`.
- La base `app/api/progreso.db` es local y está ignorada por git.
- La interfaz es HTML y JavaScript simple (`app/index.html`); la app React sigue pendiente de decisión.

## Entornos de prueba

- **AWS Emulator oficial** (`aws/aws-emulator`, 1.0.1214): principal. Control plane fiel medido contra AWS, en `https://127.0.0.1:9297`.
- **Floci** (2.6.0): respaldo. Más servicios y data plane amplio, en `http://127.0.0.1:4566`.
- Ninguno es AWS real: no se practican facturación, soporte ni regiones reales. Para esos módulos se usa documentación y la consola real en modo lectura.

## Seguridad

- Solo credenciales dummy locales contra `localhost`. Nunca claves reales de AWS.
- Los emuladores escuchan únicamente en `127.0.0.1`.
- Las credenciales del emulador oficial viven en `%USERPROFILE%\.aws\emulator`, fuera del repositorio.
- Auditorías de terceros en `SECURITY_BASELINE.md`.

## Problemas comunes

- `running scripts is disabled`: usa `Set-ExecutionPolicy -Scope Process Bypass -Force` en la sesión, o `powershell -ExecutionPolicy Bypass -File .\script.ps1`.
- `aws no se reconoce`: abre una terminal nueva tras instalar la CLI.
- `pull access denied` / imagen no encontrada: el registry local no está corriendo o falta la imagen (`docker start registry`).

## Documentación del proyecto

- `PLAN.md`: diseño completo, ruta de labs y criterios de evaluación.
- `AGENTS.md`: estado, principios y pendientes.
- `SECURITY_BASELINE.md`: línea base de seguridad de las piezas usadas.
- `docs/runbook-entorno.md`: arranque, parada, problemas comunes y limpieza del entorno local.

---

> Conexiones: [[AWS Skill constructor]] · [[PLAN]] · [[labs/00-setup/README|Lab 0]] · [[labs/01-fundaciones/README|Lab 1]] · [[tutor/README|Tutor AWS]]
