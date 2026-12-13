---
tags:
  - project/aws-skill-constructor
  - security/baseline
  - docs/audit
---
# Línea base de seguridad

Registro de auditorías de terceros usados en este proyecto. Protocolo aplicado: skill `security-baseline-check`.

> [!warning] Alcance
> Revisión de línea base, no auditoría exhaustiva línea por línea. Escaneos de imágenes con trivy 0.77.0 (base de datos del 2026-12-08); syft y grype disponibles para repetir.

Fecha de las auditorías: 2026-12-08. Máquina: Windows 11, Docker 29.10.1.

---

## AWS CLI (2.43.4)

- Fuente / Alcance: MSI oficial `https://awscli.amazonaws.com/AWSCLIV2-2.43.4.msi` vía winget (`Amazon.AWSCLI`, instalación de máquina en `C:\Program Files\Amazon\AWSCLIV2`). winget verificó el hash del instalador. Alcance: máquina, pedido por el usuario.
- Hooks registrados: ninguno propio de esta instalación.
- Llamadas de red: las propias del uso normal de la CLI a los endpoints configurados; con `AWS_ENDPOINT_URL` apunta solo al emulador local.
- Veredicto: aprobado.
- Notas: herramienta oficial de AWS; en este proyecto no se usan credenciales reales.

---

## AWS Emulator oficial (1.0.1214, imagen local `aws-emulator:1.0.1214`)

- Fuente / Alcance: https://github.com/aws/aws-emulator (CC0-1.0, AWS oficial, release del 2026-12-07). Imagen construida localmente con `scripts/emulator/Dockerfile`: base `public.ecr.aws/amazonlinux/amazonlinux:2023-minimal` (digest fijado en el build) más el RPM oficial de `downloads.aws.com`. La firma RSA del RPM está presente; la clave no está importada en la imagen base, por eso aparece el aviso NOKEY. Alcance: proyecto, local.
- Ejecución: usuario 1000, sin privilegios extra. Publicado solo en `127.0.0.1:9297`; dentro del contenedor escucha en 0.0.0.0 porque Docker necesita mapear el puerto. TLS con CA autofirmada local (`~\.aws\emulator\9297\ca.pem`).
- Telemetría: activada por defecto. Desactivada con `EMULATOR_TELEMETRY=off` y `[telemetry] enabled = false` en `~\.aws\emulator\config.toml`; el arranque lo confirma ("disabled").
- Escaneo: trivy (CRITICAL, HIGH) con 0 hallazgos; SBOM reproducible con syft.
- Veredicto: aprobado con reservas.
- Reservas: proyecto joven; AWS declara que el emulador no es para producción ni para probar seguridad; no introducir datos reales. Repetir el escaneo al actualizar la versión.
- 2026-12-12: el canal LTS pasó de 1.0.1111 a 1.0.1214; se adoptó la nueva versión tras reejecutar los smoke tests. La versión esperada vive en `scripts/emulador-version.ps1` y el setup la verifica tras cada build.

---

## Floci (2.6.0, imagen `docker.io/floci/floci:2.6.0`)

- Fuente / Alcance: https://github.com/floci-io/floci (MIT). Digest verificado: `sha256:8e4febf54c41f18b68d7970e81143fea68ed5f50c54688fae0f23a122587a7b5`, coincide con el index publicado en Docker Hub. Alcance: proyecto, local.
- Ejecución: el contenedor corre como root (la imagen no define USER) con entrypoint `docker-entrypoint.sh`; el CMD incluye `-Dfloci.security.allow-unsafe-network-exposure=true`, por eso se publica exclusivamente en `127.0.0.1:4566`.
- Socket de Docker: NO montado. Sin él Floci conserva el control plane de servicios como RDS, EC2 o Lambda pero no ejecuta contenedores reales. Montar `docker.sock` equivale a dar acceso root sobre el host: decisión deliberada de no hacerlo.
- Llamadas de red: sirve en 4566; sin token ni cuenta. Telemetría: el proyecto declara "no telemetry"; no verificado de forma exhaustiva.
- Escaneo: trivy (CRITICAL, HIGH) con 0 hallazgos en paquetes del SO (imagen nativa Quarkus, sin archivos de lenguaje detectables).
- Veredicto: aprobado con reservas.
- Reservas: proyecto joven, corre como root y no tiene auditoría de código exhaustiva; no usar con datos sensibles. Repetir al actualizar.

---

## Smoke tests (2026-12-08)

| Emulador | Endpoint | STS | S3 (mb, put, ls, get) | DynamoDB | IAM |
|---|---|---|---|---|---|
| AWS Emulator 1.0.1214 | https://127.0.0.1:9297 | OK | OK | OK | OK |
| Floci 2.6.0 | http://127.0.0.1:4566 | OK | OK | OK | OK |

Credenciales dummy: el emulador oficial las genera en `~\.aws\emulator\9297\emulator_credentials` (fuera del repo); Floci usa `test`/`test`.

## archify (skill de agente, 3.3.5)

- Fuente / Alcance: https://github.com/tt-a1i/archify (Apache-2.0; sitio oficial archify.si). Instalada a nivel global en `~/.config/opencode/skills/archify` copiando el árbol revisado (671 archivos, 23.9 MB) en lugar de ejecutar el instalador `npx`; el doctor de la skill queda en verde.
- Hooks registrados: ninguno de instalación (es una skill de archivos que el agente invoca).
- Ejecución de procesos: `child_process` para git, compilador de TypeScript, navegador headless y servidor de vista previa, parte de sus funciones declaradas (generar y validar diagramas).
- Llamadas de red: chequeo de actualizaciones contra `https://archify.si/skill-updates/archify/stable.json` (timeout 1 s, respuesta acotada, sin datos del usuario; desactivable con `ARCHIFY_UPDATE_CHECK_DISABLED=1`). En el módulo de análisis de código, la API de GitHub solo si existe `GH_TOKEN`/`GITHUB_TOKEN`. Sin telemetría propia detectada en el grep.
- Veredicto: aprobado con reservas.
- Reservas: no es una auditoría línea por línea de 671 archivos; incluye bundles de terceros (three.js, compilador de TypeScript); corre con los permisos del usuario. Repetir la revisión al actualizar de versión y no usarla con contenido no confiable.

## Herramientas de desarrollo (PSScriptAnalyzer 1.25.0, Pester 6.3.0)

- Fuente / Alcance: PSGallery (módulos oficiales de Microsoft/PowerShell). Uso local de desarrollo para lint y pruebas; no se ejecutan en los labs ni se distribuyen al alumno.
- Veredicto: aprobado con reservas.
- Reservas: sin revisión de código exhaustiva; se usan versiones fijas y no se les pasan datos no confiables.

---

> Conexiones: [[AWS Skill constructor]] · [[PLAN]] · [[AGENTS]]
