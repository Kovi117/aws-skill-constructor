---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/04-almacenamiento
---
# Lab 4: almacenamiento avanzado con S3

- Módulo del curso: Storage (6).
- Objetivo de aprendizaje: configurar un bucket como lo haría un equipo real: versionado, ciclo de vida, cifrado, política mínima, bloqueo de acceso público y hosting estático.
- Duración estimada: 60 a 90 minutos.
- Requisitos: Lab 0 aprobado, entorno del AWS Emulator oficial cargado.

## Escenario

Nimbus Metrics publica reportes mensuales. Un error humano sobrescribió un reporte y se perdió el original: hace falta historial. Los reportes viejos no deben acumularse eternamente. Los datos deben estar cifrados en reposo. Solo la carpeta de reportes debe ser legible desde fuera, y una página de estado debe servirse desde el mismo bucket.

## Conceptos antes de tocar comandos

- **Versionado**: conserva cada versión. Borrar un objeto no lo destruye: crea un *delete marker*.
- **Ciclo de vida**: reglas de expiración y transición entre clases (Standard, IA, Glacier).
- **Cifrado en reposo**: SSE-S3 (AES256 gestionado por S3), SSE-KMS (clave KMS con control y auditoría) o SSE-C (tú aportas la clave). En tránsito: HTTPS.
- **Política de bucket**: permisos sobre el recurso. IAM es la identidad; la política de bucket es el recurso.
- **Block Public Access**: cuatro interruptores que impiden exposiciones accidentales. Por defecto, todo bloqueado.
- **Hosting estático**: S3 puede servir `index.html` y una página de error por HTTP.
- **Durabilidad vs disponibilidad**: S3 promete 11 nueves de durabilidad del dato; la disponibilidad depende de la clase y la región.
- **Región**: el bucket es regional aunque su nombre sea único a nivel global.

## Pasos

### 1. Carga el entorno

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
. .\scripts\use-aws-emulator.ps1
$bucket = "nimbus-reports-lab04"
```

### 2. Bucket con versionado

```powershell
aws s3 mb s3://$bucket
aws s3api put-bucket-versioning --bucket $bucket --versioning-configuration Status=Enabled
aws s3api get-bucket-versioning --bucket $bucket
```

### 3. Dos versiones del mismo reporte

```powershell
"reporte mensual v1" | Set-Content "$env:TEMP\reporte-v1.txt"
aws s3 cp "$env:TEMP\reporte-v1.txt" s3://$bucket/reportes/mensual.txt
"reporte mensual v2 corregido" | Set-Content "$env:TEMP\reporte-v2.txt"
aws s3 cp "$env:TEMP\reporte-v2.txt" s3://$bucket/reportes/mensual.txt
aws s3api list-object-versions --bucket $bucket --query "Versions[].[VersionId,IsLatest,Key]"
```

Hay dos versiones del mismo objeto: el versionado te permitiría recuperar la v1.

### 4. Ciclo de vida

```powershell
$lifecycle = '{"Rules":[{"ID":"expirar-reportes","Status":"Enabled","Filter":{"Prefix":"reportes/"},"Expiration":{"Days":30},"NoncurrentVersionExpiration":{"NoncurrentDays":7}}]}'
$lifecycle | Set-Content -Encoding ascii "$env:TEMP\lifecycle.json"
aws s3api put-bucket-lifecycle-configuration --bucket $bucket --lifecycle-configuration "file://$($env:TEMP -replace '\\','/')/lifecycle.json"
aws s3api get-bucket-lifecycle-configuration --bucket $bucket
```

> [!warning] Versionado y ciclo de vida
> En un bucket versionado, `Expiration` expira la versión actual y deja un delete marker: las versiones anteriores siguen ocupando espacio. `NoncurrentVersionExpiration` las elimina a los 7 días. Borrar es una decisión de retención, no un ajuste inocuo.

### 5. Cifrado por defecto

```powershell
$enc = '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
$enc | Set-Content -Encoding ascii "$env:TEMP\enc.json"
aws s3api put-bucket-encryption --bucket $bucket --server-side-encryption-configuration "file://$($env:TEMP -replace '\\','/')/enc.json"
aws s3api get-bucket-encryption --bucket $bucket
```

### 6. Bloqueo de acceso público y política acotada

```powershell
aws s3api put-public-access-block --bucket $bucket --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=false,RestrictPublicBuckets=false
aws s3api get-public-access-block --bucket $bucket
$policy = '{"Version":"2012-10-17","Statement":[{"Sid":"LecturaPublicaAcotada","Effect":"Allow","Principal":"*","Action":"s3:GetObject","Resource":["arn:aws:s3:::' + $bucket + '/reportes/*","arn:aws:s3:::' + $bucket + '/index.html","arn:aws:s3:::' + $bucket + '/error.html"]}]}'
$policy | Set-Content -Encoding ascii "$env:TEMP\policy.json"
aws s3api put-bucket-policy --bucket $bucket --policy "file://$($env:TEMP -replace '\\','/')/policy.json"
aws s3api get-bucket-policy --bucket $bucket --query Policy --output text
```

Se abre solo la política pública (`BlockPublicPolicy=false`) y la política permite únicamente leer `reportes/*` y los dos objetos del sitio (`index.html`, `error.html`), nada más. Sin esos dos objetos en la política, el sitio del paso 7 daría acceso denegado en AWS real.

### 7. Página de estado como sitio estático

```powershell
'<h1>Nimbus: estado operativo</h1>' | Set-Content "$env:TEMP\index.html"
'<h1>Error</h1>' | Set-Content "$env:TEMP\error.html"
aws s3 cp "$env:TEMP\index.html" s3://$bucket/index.html
aws s3 cp "$env:TEMP\error.html" s3://$bucket/error.html
$website = '{"IndexDocument":{"Suffix":"index.html"},"ErrorDocument":{"Key":"error.html"}}'
$website | Set-Content -Encoding ascii "$env:TEMP\website.json"
aws s3api put-bucket-website --bucket $bucket --website-configuration "file://$($env:TEMP -replace '\\','/')/website.json"
aws s3api get-bucket-website --bucket $bucket
```

> [!note] Límite del emulador
> La configuración se guarda y se puede consultar, pero el emulador no sirve el sitio por HTTP: se valida la configuración, no el serving.

### 8. Verifica

```powershell
.\labs\04-almacenamiento\verify-lab04.ps1
```

### 9. Limpia (con versiones)

```powershell
aws s3api list-object-versions --bucket $bucket --query "{Objects: Versions[].{Key:Key,VersionId:VersionId}}" --output json | Set-Content "$env:TEMP\versions.json"
aws s3api delete-objects --bucket $bucket --delete "file://$($env:TEMP -replace '\\','/')/versions.json"
aws s3api delete-bucket-policy --bucket $bucket
aws s3api delete-bucket-website --bucket $bucket
aws s3 rb s3://$bucket
```

`rb --force` no basta con versionado: hay que borrar las versiones explícitamente.

## Entregable

Pega al tutor:

1. La salida de `verify-lab04.ps1`.
2. La salida de `list-object-versions` y de `get-bucket-policy`.
3. Explica en dos o tres frases: qué pasa al borrar un objeto versionado, la diferencia entre IAM y política de bucket, y cuándo elegirías SSE-KMS en vez de SSE-S3.

## Criterios de aceptación

- Versionado activo con al menos dos versiones del reporte.
- Regla de ciclo de vida: expiración de 30 días sobre `reportes/` y de versiones no actuales a los 7 días.
- Cifrado por defecto AES256.
- Public access block con los cuatro valores del lab y política limitada a `reportes/*` más `index.html` y `error.html`.
- Website con `index.html` como documento de índice.
- El verificador termina con todos los criterios en PASS.

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación funcional (verify-lab04.ps1 completo en PASS) | 40 |
| Buenas prácticas (cifrado, política mínima, PAB, lifecycle, limpieza de versiones) | 25 |
| Explicación conceptual (delete marker, IAM vs bucket policy, SSE) | 20 |
| Documentación (evidencia y comandos reproducibles) | 15 |

Para aprobar: 70 o más.

---

> Conexiones: [[AWS Skill constructor]] · [[labs/03-redes/README|Lab 3]] · [[tutor/README|Tutor AWS]]
