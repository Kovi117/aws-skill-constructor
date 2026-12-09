---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/00-setup
---
# Lab 0: prepara tu estación de trabajo

- Módulo del curso: Introduction to the Cloud (módulo 1).
- Objetivo de aprendizaje: entender qué es un emulador de AWS, qué no reproduce, y dejar la CLI y el tutor listos para estudiar sin cuenta ni coste.
- Duración estimada: 45 a 60 minutos.
- Requisitos: Windows con PowerShell, Docker Desktop en marcha, AWS CLI v2, Ollama con `aws-tutor`, registry local con las imágenes del emulador.

## Escenario

Nimbus Metrics empieza a operar. Antes de crear nada en la nube, el equipo monta una estación de trabajo local donde se pueda practicar con la API de AWS sin gastar un dólar.

## Pasos

### 1. Arranca los emuladores

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\scripts\start-emuladores.ps1
```

Deben aparecer `aws-emulator` en el puerto 9297 y `floci` en el 4566, ambos enlazados a 127.0.0.1.

### 2. Carga el entorno del emulador oficial

```powershell
. .\scripts\use-aws-emulator.ps1
aws sts get-caller-identity
```

`sts get-caller-identity` devuelve la cuenta emulada (`000000000000`) y el ARN del usuario emulado. La CLI usa variables de entorno de la sesión: `AWS_ENDPOINT_URL`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` y `AWS_CA_BUNDLE`.

### 3. Primeros comandos

```powershell
aws s3 mb s3://nimbus-lab00
aws s3 ls
aws dynamodb list-tables
aws iam list-users
aws s3 rb s3://nimbus-lab00
```

Compara: unos servicios son globales (IAM) y otros viven por región (S3, DynamoDB).

### 4. Cambia a Floci y compara

En la misma terminal:

```powershell
. .\scripts\use-floci.ps1
aws sts get-caller-identity
aws s3 mb s3://nimbus-lab00-floci
aws s3 ls
aws s3 rb s3://nimbus-lab00-floci
```

El ARN de identidad es distinto (`root`), pero los comandos funcionan igual. La misma CLI sirve para AWS real y para cualquier emulador: solo cambia el endpoint.

### 5. Verifica la estación

```powershell
.\labs\00-setup\verify-lab00.ps1
```

Salida esperada: todos los criterios en `[PASS]` y `Resultado: 4 PASS, 0 FAIL`.

## Entregable

Pega al tutor:

1. La salida completa de `verify-lab00.ps1`.
2. La salida de `aws sts get-caller-identity` en cada emulador.
3. Respuestas breves a estas preguntas:
   - ¿Dónde viven las credenciales del emulador oficial y por qué no deben ir al repositorio?
   - ¿Por qué IAM responde igual en cualquier región y S3 no?
   - ¿Qué partes del curso no se pueden practicar aquí (facturación, soporte, regiones reales) y cómo las cubrirás?

## Criterios de aceptación

- El verificador termina con 4 PASS y 0 FAIL.
- Las credenciales usadas son dummy y el endpoint es localhost.
- Las respuestas distinguen lo emulado de lo real.

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación funcional (verify-lab00.ps1 en PASS, evidencia literal) | 40 |
| Buenas prácticas (sin credenciales reales, loopback, limpieza de recursos) | 25 |
| Explicación conceptual de las 3 preguntas | 20 |
| Documentación (notas claras, comandos reproducibles) | 15 |

Para aprobar: 70 o más. El tutor no desbloquea el Lab 1 sin aprobar este.

## Limpieza

`.\scripts\stop-emuladores.ps1` detiene ambos emuladores (los recursos en memoria se pierden). El estado del emulador oficial se conserva en `%USERPROFILE%\.aws\emulator`.

---

> Conexiones: [[AWS Skill constructor]] · [[labs/01-fundaciones/README|Lab 1]] · [[tutor/README|Tutor AWS]]
