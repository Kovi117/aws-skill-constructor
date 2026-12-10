---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/07-seguridad
---
# Lab 7: seguridad en la cuenta (IAM fino, KMS y CloudTrail)

- Módulo del curso: Security (9).
- Objetivo de aprendizaje: aplicar mínimo privilegio de forma comprobable (denegar y luego permitir), cifrar datos con KMS y auditar la actividad con CloudTrail.
- Duración estimada: 60 a 90 minutos.
- Requisitos: Lab 0 aprobado, entorno del AWS Emulator oficial cargado.

## Escenario

Nimbus Metrics recibe a una auditora externa. Debe tener el acceso mínimo posible, los datos sensibles deben estar cifrados con una clave propia de la empresa y toda la actividad debe quedar registrada. Tú montas las tres capas.

## Conceptos antes de tocar comandos

- **Mínimo privilegio**: empieza sin permisos y concede solo la acción necesaria, no al revés.
- **IAM**: identidad (usuario, rol, grupo) más política (qué permite o niega). Se evalúa en cada petición.
- **KMS**: claves gestionadas para cifrar datos. La clave nunca sale del servicio; la CLI devuelve el texto cifrado en base64 y el descifrado en base64.
- **CloudTrail**: registro de auditoría de las llamadas a la API. Necesita un bucket S3 con una política que permita a CloudTrail escribir.
- **Defensa en capas**: identidad (quién), datos (cifrado) y auditoría (qué pasó) son controles distintos.

## Pasos

### 1. Carga el entorno

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
. .\scripts\use-aws-emulator.ps1
```

### 2. Crea la auditora sin permisos

```powershell
aws iam create-user --user-name nimbus-auditor
$keys = aws iam create-access-key --user-name nimbus-auditor --query "AccessKey.[AccessKeyId,SecretAccessKey]" --output text
$parts = $keys -split "\s+"
$env:AWS_ACCESS_KEY_ID = $parts[0]
$env:AWS_SECRET_ACCESS_KEY = $parts[1]
aws s3 ls
```

La última orden debe fallar con `AccessDenied`: la usuaria existe pero no puede hacer nada. Estas claves son locales y dummy, pero trátalas como un secreto: no las pegues en el chat ni en el repositorio.

### 3. Vuelve a la identidad del emulador y concede lo mínimo

```powershell
. .\scripts\use-aws-emulator.ps1
$policyDoc = '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":"s3:ListAllMyBuckets","Resource":"*"}]}'
$policyDoc | Set-Content -Encoding ascii "$env:TEMP\allow-list.json"
$pArn = aws iam create-policy --policy-name nimbus-auditor-listar --policy-document "file://$($env:TEMP -replace '\\','/')/allow-list.json" --query Policy.Arn --output text
aws iam attach-user-policy --user-name nimbus-auditor --policy-arn $pArn
```

La política la crea el administrador: la auditora no puede darse permisos a sí misma.

### 4. Prueba con las credenciales de la auditora

```powershell
$env:AWS_ACCESS_KEY_ID = $parts[0]
$env:AWS_SECRET_ACCESS_KEY = $parts[1]
aws s3 ls
. .\scripts\use-aws-emulator.ps1
```

Ahora sí lista. Es la misma petición, distinta política: IAM decide en cada llamada.

### 5. Clave KMS y cifrado de ida y vuelta

```powershell
$key = aws kms create-key --description "Clave de datos de Nimbus" --query "KeyMetadata.KeyId" --output text
aws kms create-alias --alias-name alias/nimbus-lab --target-key-id $key
$blob = aws kms encrypt --key-id alias/nimbus-lab --plaintext "dato secreto" --cli-binary-format raw-in-base64-out --query CiphertextBlob --output text
[IO.File]::WriteAllBytes("$env:TEMP\blob.bin", [Convert]::FromBase64String($blob))
$plain = aws kms decrypt --ciphertext-blob "fileb://$($env:TEMP -replace '\\','/')/blob.bin" --query Plaintext --output text
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($plain))
aws kms describe-key --key-id $key --query "KeyMetadata.[KeyId,KeyState,Origin]"
aws kms enable-key-rotation --key-id $key
```

Debe imprimir `dato secreto`. La CLI transporta blobs en base64: por eso se decodifica al final.

### 6. Auditoría con CloudTrail

```powershell
$bucket = "nimbus-trail-lab07"
aws s3 mb s3://$bucket
$trailPolicy = '{"Version":"2012-10-17","Statement":[{"Sid":"CloudTrailAcl","Effect":"Allow","Principal":{"Service":"cloudtrail.amazonaws.com"},"Action":"s3:GetBucketAcl","Resource":"arn:aws:s3:::' + $bucket + '"},{"Sid":"CloudTrailWrite","Effect":"Allow","Principal":{"Service":"cloudtrail.amazonaws.com"},"Action":"s3:PutObject","Resource":"arn:aws:s3:::' + $bucket + '/AWSLogs/000000000000/*","Condition":{"StringEquals":{"s3:x-amz-acl":"bucket-owner-full-control"}}}]}'
$trailPolicy | Set-Content -Encoding ascii "$env:TEMP\trail-policy.json"
aws s3api put-bucket-policy --bucket $bucket --policy "file://$($env:TEMP -replace '\\','/')/trail-policy.json"
aws cloudtrail create-trail --name nimbus-trail --s3-bucket-name $bucket
aws cloudtrail start-logging --name nimbus-trail
aws cloudtrail get-trail-status --name nimbus-trail --query IsLogging
aws cloudtrail lookup-events --max-results 5 --query "Events[].[EventName,EventTime]"
```

Sin la política del bucket, `create-trail` falla con `InsufficientS3BucketPolicyException`: CloudTrail necesita permiso para escribir sus logs.

### 7. Verifica

```powershell
.\labs\07-seguridad\verify-lab07.ps1
```

### 8. Limpia

```powershell
foreach ($k in (aws iam list-access-keys --user-name nimbus-auditor --query "AccessKeyMetadata[].AccessKeyId" --output text)) { aws iam delete-access-key --user-name nimbus-auditor --access-key-id $k }
aws iam detach-user-policy --user-name nimbus-auditor --policy-arn $pArn
aws iam delete-policy --policy-arn $pArn
aws iam delete-user --user-name nimbus-auditor
aws kms delete-alias --alias-name alias/nimbus-lab
aws kms schedule-key-deletion --key-id $key --pending-window-in-days 7
aws cloudtrail stop-logging --name nimbus-trail
aws cloudtrail delete-trail --name nimbus-trail
aws s3api delete-bucket-policy --bucket $bucket
aws s3 rb s3://$bucket --force
```

## Entregable

Pega al tutor:

1. La salida de `verify-lab07.ps1`.
2. Las dos salidas de `aws s3 ls` (denegada y permitida).
3. Explica en dos o tres frases: por qué se empieza denegando, qué protege KMS y qué aporta CloudTrail aunque el ataque ya ocurrió.

## Criterios de aceptación

- Usuaria `nimbus-auditor` con una única política acotada a `s3:ListAllMyBuckets`.
- Clave KMS con alias `alias/nimbus-lab`, habilitada, y cifrado/descifrado comprobados.
- Trail `nimbus-trail` con logging activo y eventos registrados.
- El verificador termina con todos los criterios en PASS.

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación funcional (verify-lab07.ps1 completo en PASS) | 40 |
| Buenas prácticas (claves tratadas como secretos, política mínima, rotación, limpieza de claves) | 25 |
| Explicación conceptual (deny por defecto, KMS, auditoría) | 20 |
| Documentación (evidencia de denegación y permiso) | 15 |

Para aprobar: 70 o más.

---

> Conexiones: [[AWS Skill constructor]] · [[labs/06-analitica/README|Lab 6]] · [[tutor/README|Tutor AWS]]
