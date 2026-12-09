---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/01-fundaciones
---
# Lab 1: fundaciones de identidad, regiones y almacenamiento

- Módulos del curso: Introduction to the Cloud (1) y Going Global (4).
- Objetivo de aprendizaje: distinguir lo global de lo regional, crear identidades IAM con mínimo privilegio y guardar objetos en S3.
- Duración estimada: 60 a 90 minutos.
- Requisitos: Lab 0 aprobado y el entorno del emulador oficial cargado.

## Escenario

Nimbus Metrics contrata a su primera analista. Necesita leer los reportes compartidos, pero nada más. Y la aplicación de ingesta necesitará un rol que Lambda pueda asumir. Tú diseñas esos accesos.

## Conceptos antes de tocar comandos

- **IAM es global**: usuarios, grupos, roles y políticas son iguales en todas las regiones.
- **S3 es regional**: cada bucket vive en una región, aunque el nombre sea único a nivel global.
- **Mínimo privilegio**: una política debe nombrar acciones y recursos concretos, nunca `Action: "*"` con `Resource: "*"`.

## Pasos

### 1. Prepara variables y bucket

```powershell
. .\scripts\use-aws-emulator.ps1
$bucket = "nimbus-shared-lab01"
aws s3 mb s3://$bucket
"reporte mensual de Nimbus" | Set-Content "$env:TEMP\nimbus-reporte.txt"
aws s3 cp "$env:TEMP\nimbus-reporte.txt" s3://$bucket/
aws s3 ls s3://$bucket/
aws s3api get-bucket-location --bucket $bucket
```

`get-bucket-location` devuelve `null` para `us-east-1`: es la convención de AWS para la región por defecto.

### 2. Crea el grupo y la analista

```powershell
aws iam create-group --group-name nimbus-readers
aws iam create-user --user-name nimbus-analyst
aws iam add-user-to-group --user-name nimbus-analyst --group-name nimbus-readers
```

Los permisos van al grupo, no al usuario: si mañana entra otra analista, se suma al grupo y hereda lo mismo.

### 3. Escribe la política de mínimo privilegio

```powershell
$policyDoc = '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":["s3:GetObject","s3:ListBucket"],"Resource":["arn:aws:s3:::' + $bucket + '","arn:aws:s3:::' + $bucket + '/*"]}]}'
$policyDoc | Set-Content -Encoding ascii "$env:TEMP\nimbus-s3-read.json"
$policyArn = aws iam create-policy --policy-name nimbus-s3-read --policy-document "file://$($env:TEMP -replace '\\','/')/nimbus-s3-read.json" --query Policy.Arn --output text
$policyArn
aws iam attach-group-policy --group-name nimbus-readers --policy-arn $policyArn
aws iam list-attached-group-policies --group-name nimbus-readers
```

> [!note] Por qué un archivo y no JSON en línea
> PowerShell 5.1 altera las comillas dobles al pasarlas a programas nativos. Por eso la CLI recibe el documento con `file://`.

### 4. Crea el rol para Lambda

```powershell
$trust = '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"lambda.amazonaws.com"},"Action":"sts:AssumeRole"}]}'
$trust | Set-Content -Encoding ascii "$env:TEMP\nimbus-trust.json"
aws iam create-role --role-name nimbus-app-role --assume-role-policy-document "file://$($env:TEMP -replace '\\','/')/nimbus-trust.json"
aws iam get-role --role-name nimbus-app-role --query Role.AssumeRolePolicyDocument
```

La trust policy responde "quién puede asumir este rol": solo el servicio Lambda.

### 5. Inspecciona lo que construiste

```powershell
aws iam get-user --user-name nimbus-analyst
aws iam list-groups-for-user --user-name nimbus-analyst
aws iam get-role --role-name nimbus-app-role
```

### 6. Verifica

```powershell
.\labs\01-fundaciones\verify-lab01.ps1
```

## Entregable

Pega al tutor:

1. La salida de `verify-lab01.ps1`.
2. La salida de `aws iam list-attached-group-policies --group-name nimbus-readers` y de `aws s3api get-bucket-location --bucket $bucket`.
3. Explica en dos o tres frases: por qué la política está en el grupo y no en el usuario, y por qué `Resource` nombra el bucket y sus objetos por separado.

## Criterios de aceptación

- Usuario, grupo, política y rol existen y están vinculados correctamente.
- La política no permite `*` en acciones ni recursos.
- El verificador termina con todos los criterios en PASS.

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación funcional (verify-lab01.ps1 completo en PASS) | 40 |
| Buenas prácticas (mínimo privilegio, grupo en vez de usuario, trust policy acotada) | 25 |
| Explicación conceptual (global vs regional, políticas) | 20 |
| Documentación (evidencia y comandos reproducibles) | 15 |

Para aprobar: 70 o más.

## Reiniciar el lab

Si repites el lab, limpia primero:

```powershell
aws iam detach-group-policy --group-name nimbus-readers --policy-arn $policyArn
aws iam delete-policy --policy-arn $policyArn
aws iam remove-user-from-group --user-name nimbus-analyst --group-name nimbus-readers
aws iam delete-group --group-name nimbus-readers
aws iam delete-user --user-name nimbus-analyst
aws iam delete-role --role-name nimbus-app-role
aws s3 rb s3://$bucket --force
```

---

> Conexiones: [[AWS Skill constructor]] · [[labs/00-setup/README|Lab 0]] · [[tutor/README|Tutor AWS]]
