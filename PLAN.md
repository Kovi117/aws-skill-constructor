---
tags:
  - project/aws-skill-constructor
  - docs/plan
---
# Plan: ruta práctica de AWS Cloud Practitioner Essentials

Estado: aprobado el 2026-12-08. Fases 0 a 4 completadas; fase 5 parcial (pendiente la revisión visual de los diagramas).

> [!info] Seguimiento
> Avance y pendientes en `AGENTS.md`. Entorno y problemas comunes en `docs/runbook-entorno.md`.

## Objetivo

Convertir el curso AWS Cloud Practitioner Essentials (AWS Skill Builder, 13 módulos, 12 h 45 min) en una ruta de laboratorio guiada por un tutor local, con prácticas verificables en emuladores de AWS y una calificación objetiva.

## Decisiones (2026-12-08)

| Tema | Decisión |
|---|---|
| Emulador principal | `aws/aws-emulator` oficial (CC0, sin cuenta), en Docker |
| Respaldo | Floci (MIT) para operaciones que el oficial no cubra |
| Descartado como principal | LocalStack Hobby: exige cuenta y auth token; gratis solo para uso no comercial |
| AWS CLI | AWS CLI v2 oficial vía winget |
| Tutor | Modelfile de Ollama sobre `qwen3.5:4b` (`gemma4:e4b` como alternativa) |
| Ritmo | A tu ritmo, sin calendario |

## El curso

Temario oficial verificado (actualización de junio de 2025):

1. Introduction to the Cloud
2. Compute in the Cloud
3. Exploring Compute Services
4. Going Global
5. Networking
6. Storage
7. Databases
8. AI/ML and Data Analytics
9. Security
10. Monitoring, Compliance, and Governance in the AWS Cloud
11. Pricing and Support
12. Migrating to the AWS Cloud
13. Well-Architected Solutions

Fuente: https://skillbuilder.aws/learn/94T2BEN85A/aws-cloud-practitioner-essentials

> [!note] Límite conocido
> Las lecciones, videos y knowledge checks viven detrás de la cuenta de Skill Builder. Este proyecto construye los labs a partir del temario oficial y de la documentación de AWS. Si el usuario aporta sus notas o transcripciones, se integran.

## Entornos de prueba

| Criterio | AWS Emulator oficial | Floci | LocalStack Hobby |
|---|---|---|---|
| Licencia | CC0-1.0 | MIT | Restringida; Hobby no comercial |
| Cuenta o token | No | No | Sí, obligatorio desde 2026-03-23 |
| Enfoque | Control plane con fidelidad medida | 138 servicios, data plane con Docker real | 30+ servicios, UI web |
| Windows | Docker | Docker o binario | Docker |
| Riesgo | Proyecto joven; telemetría activa por defecto (se apaga) | Proyecto joven; fidelidad variable | Límites de plan; token como secreto |

Reglas de uso:

- Emuladores solo en 127.0.0.1 y con credenciales dummy.
- Consola real de AWS solo lectura (facturación, soporte, Trusted Advisor) para los módulos de pricing y global.
- Smoke test de compatibilidad antes de escribir cada lab.

## Ruta de laboratorios

Hilo conductor: Nimbus Metrics, SaaS ficticio de métricas, que evoluciona lab a lab.

| Lab | Módulos | Escenario | Servicios | Entregable verificable |
|---|---|---|---|---|
| 0 | Setup | Preparar la estación de trabajo | Docker, AWS CLI, emuladores | `aws sts get-caller-identity` contra el emulador y bucket de prueba |
| 1 | 1, 4 | Fundaciones: regiones, identidad, almacenamiento base | IAM, STS, S3 | Usuario/rol con política mínima, región elegida con criterio, bucket central |
| 2 | 2, 3 | Primer cómputo: VM vs serverless | EC2, Lambda, S3 | EC2 con user-data y Lambda invocada; comparación documentada |
| 3 | 5 | Red privada de la plataforma | VPC, subredes, security groups | VPC con 2 subredes y SG restringido + diagrama |
| 4 | 6 | Almacén de reportes | S3 | Bucket con versioning, lifecycle, cifrado, política y hosting estático |
| 5 | 7 | Datos de clientes | DynamoDB, RDS | Tabla con GSI y backup; RDS PostgreSQL mínimo si el emulador lo permite |
| 6 | 8 | Analítica ligera | S3, Athena, Glue Data Catalog | Consulta SQL sobre un CSV en S3 ejecutada en Athena |
| 7 | 9 | Endurecimiento de seguridad | IAM, KMS, CloudTrail | Política de mínimo privilegio probada (permitida y denegada), clave KMS, auditoría |
| 8 | 10 | Operación y monitoreo | CloudWatch, SNS | Alarma con acción SNS y retención de logs configurada |
| 9 | 11, 12 | Costos y decisión de migración | Pricing Calculator, TCO | Estimación mensual y comparación on-premise vs AWS con supuestos |
| Examen medio | 1 a 7 | Caso nuevo | Combinado | 10 preguntas + reto práctico de 45 min |
| Capstone | 13 y repaso | Mini app de 3 capas | S3, Lambda, DynamoDB, SQS, SNS, CloudWatch | App desplegada, diagrama e informe Well-Architected de los 6 pilares |

## Evaluación

- Rúbrica por lab (100 puntos): 40 verificación funcional automática (`scripts/verify-labXX.ps1`), 25 buenas prácticas AWS, 20 explicación conceptual, 15 documentación.
- Aprobación de cada lab: 70 puntos.
- Nota final: labs 60 %, examen medio 15 %, capstone 25 %.
- Escala: 90-100 excelente, 80-89 bueno, 70-79 suficiente, menos de 70 repite el lab.

## Tutor local

- `tutor/Modelfile`: `FROM qwen3.5:4b`, SYSTEM con rol de tutor de AWS en español, temperatura 0.3.
- Entrega un lab por vez; no desbloquea el siguiente sin evidencia literal del anterior.
- Evalúa con la rúbrica y calcula la nota al final.

## Artefacto

- `artifact/index.html` autocontenido y offline: ruta de aprendizaje, cheat sheet, diagramas SVG, entornos de prueba, quizzes y ejemplos.
- Tips, comandos y soluciones dentro de `<details>` cerrados por defecto.
- Espejo en Obsidian (bóveda `Kev projects`) con callouts plegables `> [!tip]-`, tags jerárquicos y MOC.
- Modo oscuro con preferencia en localStorage: es un artefacto estático sin servidor, excepción documentada.

## Estructura

```
AWS Skill constructor\
  AGENTS.md  PLAN.md  SECURITY_BASELINE.md  README.md
  tutor\        Modelfile, system prompt, rubricas\
  labs\         00-setup\ ... 09-costos\, capstone\
  scripts\      setup-emuladores.ps1, verify-labXX.ps1
  artifact\     index.html
  docs\         runbooks
```

## Fases

0. Documentos base y estructura del proyecto.
1. Entorno: AWS CLI, emuladores, línea base de seguridad, smoke tests.
2. Labs en tandas de 2 o 3, con revisión entre tandas.
3. Tutor: Modelfile y prueba real.
4. Artefacto HTML y notas de Obsidian.
5. Validación de punta a punta, examen final y memoria en mempalace.

## Criterio de done

- Cada lab incluye README, script de verificación, solución, diagrama y rúbrica.
- Todo comando documentado corre contra los emuladores fijados por digest.
- `SECURITY_BASELINE.md` con veredicto explícito de cada pieza usada.

---

> Conexiones: [[AWS Skill constructor]] · [[AGENTS]] · [[SECURITY_BASELINE]] · [[labs/00-setup/README|Lab 0]] · [[labs/01-fundaciones/README|Lab 1]]
