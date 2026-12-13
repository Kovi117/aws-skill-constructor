---
tags:
  - project/aws-skill-constructor
  - docs/agents
---
# Proyecto: AWS Skill Constructor

Objetivo: ruta de laboratorio práctico del curso AWS Cloud Practitioner Essentials (13 módulos) con tutor local, emuladores de AWS y evaluación objetiva.

Repositorio: https://github.com/Kovi117/aws-skill-constructor (privado).

Ubicación local: `C:\Users\kevin\Projects\Kev projects\AWS Skill constructor`, dentro de la bóveda de Obsidian.

## Estado

> [!info] Estado actual (2026-12-08)
> - Plan aprobado por el usuario. Fase 0 completada y fase 1 completada.
> - Decisiones: AWS Emulator oficial como principal + Floci de respaldo; AWS CLI v2 oficial; tutor sobre qwen3.5:4b; ritmo libre sin calendario.
> - Entorno listo: AWS CLI 2.43.4; AWS Emulator 1.0.1214 en https://127.0.0.1:9297; Floci 2.6.0 en http://127.0.0.1:4566; smoke tests OK (STS, S3, DynamoDB, IAM). Detalle en `SECURITY_BASELINE.md`.
> - Mempalace disponible y operativo; la skill `security-baseline-check` está disponible y se aplicó a las imágenes.
> - Tutor `aws-tutor` creado en Ollama desde `tutor/Modelfile` (qwen3.5:4b, contexto 16k) y probado con el prompt "iniciar".
> - Todas las imágenes en uso salen del registry local `127.0.0.1:5000` (excepción: `registry:2`, que es el propio registry). El MCP de mempalace apunta a la imagen local en `opencode.jsonc`.
> - Primer diagrama del curso generado con `archify` (workflow de la ruta de aprendizaje): `artifact/diagrams/ruta-de-aprendizaje.html`, validado en navegador. Fuente en `.archify/` (local, ignorado por git).
> - Labs 2 (cómputo EC2/Lambda) y 3 (VPC) escritos, probados de punta a punta contra el emulador oficial (6/6 PASS cada verificador) y con diagramas validados: `artifact/diagrams/computo-ec2-vs-lambda.html` y `artifact/diagrams/vpc-nimbus.html`.
> - Lab 4 (S3 avanzado) escrito y probado (8/8 PASS): versionado, lifecycle, cifrado, política acotada, public access block y sitio estático; diagrama `artifact/diagrams/s3-reportes.html` validado.
> - Lab 5 (DynamoDB + RDS) escrito y probado (5/5 PASS): tabla con GSI, ítems, consulta por índice, backup y ciclo de vida de una instancia RDS; diagrama `artifact/diagrams/bases-de-datos.html` validado.
> - Lab 6 (S3 + Glue + Athena) escrito y probado (5/5 PASS): data lake, tabla en el catálogo y consulta SQL agregada; diagrama `artifact/diagrams/analitica-data-lake.html` validado.
> - Lab 7 (seguridad) escrito y probado (5/5 PASS): mínimo privilegio real (AccessDenied y luego permitido), KMS con cifrado de ida y vuelta y CloudTrail registrando eventos; diagrama `artifact/diagrams/seguridad-capas.html` validado.
> - Lab 8 (monitoreo) escrito y probado (5/5 PASS): métrica custom, alarma en estado ALARM con acción SNS, suscripción SQS y logs centralizados; diagrama `artifact/diagrams/operacion-observabilidad.html` validado. Límite declarado: SNS no entrega a SQS en el emulador.
> - Lab 9 (costos y migración) escrito con plantilla de entrega y verificador de completitud (8/8 PASS con una entrega de ejemplo); diagrama `artifact/diagrams/migracion-7rs.html` validado. Con este están los 10 labs de la ruta.
> - Examen medio y capstone escritos y probados: reto de staging 4/4 (50/50) y pipeline SQS → Lambda → DynamoDB con verificador 6/6; diagrama `artifact/diagrams/capstone-pedidos.html` validado.
> - Artefacto interactivo `artifact/index.html` construido y verificado en navegador (12 tarjetas, 41 bloques plegables, sin errores de consola). Tutor reconstruido con registro de notas y calificación final integrada (probado: 85.15 con notas de ejemplo).
> - Lote D: CI en GitHub Actions (analizador estático con PSScriptAnalyzer 1.25.0, validador de estructura y Pester 6.3.0), validado en local: 0 hallazgos, estructura OK y 4/4 pruebas.

## Principios

- Emulador local primero: nunca gastar créditos por defecto; consola real de AWS solo lectura y solo donde aporta (facturación, soporte, infraestructura global).
- Todo lab se valida contra el emulador real antes de publicarse. Si una operación no se emula, se declara y se sustituye por diagrama + documentación.
- Evidencia literal: cada lab se evalúa con salidas de comandos y `scripts/verify-labXX.ps1`, no con impresiones.
- Credenciales dummy locales; jamás claves reales de AWS en el proyecto.
- Imágenes fijadas por versión y digest; emuladores escuchando solo en 127.0.0.1.
- Cada pieza de terceros pasa por `security-baseline-check` y queda registrada en `SECURITY_BASELINE.md`.

## Pendientes

- Revisión visual de los diagramas HTML: solo existe la comprobación automática de navegador.
- Endurecer el capstone: DLQ para la cola, cifrado explícito y alarmas de errores.
- Probar el tutor `aws-tutor` en una sesión de estudio real y ajustar el Modelfile si flaquea.
- Ampliar el artefacto cuando el curso lo pida (por ejemplo, exportar notas de cada lab).

---

> Conexiones: [[AWS Skill constructor]] · [[PLAN]] · [[SECURITY_BASELINE]]
