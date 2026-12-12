---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/05-bases-de-datos
---
# Lab 5: bases de datos (DynamoDB y RDS)

- Módulo del curso: Databases (7).
- Objetivo de aprendizaje: distinguir una base NoSQL gestionada (DynamoDB) de una relacional administrada (RDS) y practicar el ciclo de vida de ambas.
- Duración estimada: 60 a 90 minutos.
- Requisitos: Lab 0 aprobado, entorno del AWS Emulator oficial cargado.

## Escenario

Nimbus Metrics decide dónde guardar sus datos: las métricas por cliente, que se escriben y leen por clave a gran escala, van a DynamoDB; la facturación, con joins y transacciones, va a un RDS PostgreSQL administrado. Tú montas ambas piezas y decides por qué cada dato vive donde vive.

## Conceptos antes de tocar comandos

- **DynamoDB**: NoSQL clave-valor/documento, serverless, escala automática y latencia de milisegundos de un dígito. Pagas por capacidad o por petición.
- **Clave compuesta**: *partition key* (`pk`, HASH) decide la partición; *sort key* (`sk`, RANGE) ordena dentro de ella.
- **GSI** (índice secundario global): otra clave para consultar por un atributo distinto, por ejemplo `cliente`.
- **RDS**: base relacional administrada. AWS parchea, hace backups, ofrece Multi-AZ y réplicas de lectura; tú eliges el motor y el tamaño de instancia.
- **Cuándo cada una**: DynamoDB para acceso por clave a escala; RDS para SQL, joins, transacciones y esquema relacional.
- **Región**: ambas son regionales; los backups viven en la región.

## Pasos

### 1. Carga el entorno

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
. .\scripts\use-aws-emulator.ps1
```

### 2. Crea la tabla con un índice

```powershell
aws dynamodb create-table --table-name nimbus-metrics --attribute-definitions AttributeName=pk,AttributeType=S AttributeName=sk,AttributeType=S AttributeName=cliente,AttributeType=S --key-schema AttributeName=pk,KeyType=HASH AttributeName=sk,KeyType=RANGE --global-secondary-indexes "IndexName=por-cliente,KeySchema=[{AttributeName=cliente,KeyType=HASH}],Projection={ProjectionType=ALL}" --billing-mode PAY_PER_REQUEST
aws dynamodb wait table-exists --table-name nimbus-metrics
aws dynamodb describe-table --table-name nimbus-metrics --query "Table.[TableName,TableStatus]"
```

El waiter espera a que la tabla esté ACTIVE: en AWS real tarda, y escribir antes falla con `ResourceNotFoundException`.

### 3. Inserta dos métricas

```powershell
'{"pk":{"S":"pedido#1"},"sk":{"S":"2026-12"},"cliente":{"S":"acme"},"total":{"N":"120"}}' | Set-Content -Encoding ascii "$env:TEMP\item1.json"
'{"pk":{"S":"pedido#2"},"sk":{"S":"2026-12"},"cliente":{"S":"globex"},"total":{"N":"80"}}' | Set-Content -Encoding ascii "$env:TEMP\item2.json"
aws dynamodb put-item --table-name nimbus-metrics --item "file://$($env:TEMP -replace '\\','/')/item1.json"
aws dynamodb put-item --table-name nimbus-metrics --item "file://$($env:TEMP -replace '\\','/')/item2.json"
```

### 4. Lee por clave y consulta por índice

```powershell
'{"pk":{"S":"pedido#1"},"sk":{"S":"2026-12"}}' | Set-Content -Encoding ascii "$env:TEMP\key1.json"
aws dynamodb get-item --table-name nimbus-metrics --key "file://$($env:TEMP -replace '\\','/')/key1.json"

'{":c":{"S":"acme"}}' | Set-Content -Encoding ascii "$env:TEMP\vals.json"
aws dynamodb query --table-name nimbus-metrics --index-name por-cliente --key-condition-expression "cliente = :c" --expression-attribute-values "file://$($env:TEMP -replace '\\','/')/vals.json" --query "Items[].pk"
aws dynamodb scan --table-name nimbus-metrics --query "Count"
```

`get-item` necesita la clave completa; `query` por el GSI encuentra por cliente; `scan` lee toda la tabla (caro a escala, útil para inspeccionar).

### 5. Backup manual

```powershell
aws dynamodb create-backup --table-name nimbus-metrics --backup-name copia-lab05 --query "BackupDetails.BackupStatus"
aws dynamodb list-backups --query "BackupSummaries[?TableName=='nimbus-metrics'].BackupName"
```

### 6. Una instancia relacional administrada

```powershell
aws rds create-db-instance --db-instance-identifier nimbus-db --db-instance-class db.t3.micro --engine postgres --allocated-storage 20 --master-username admin --master-user-password "Test1234!"
aws rds wait db-instance-available --db-instance-identifier nimbus-db
aws rds describe-db-instances --db-instance-identifier nimbus-db --query "DBInstances[].[DBInstanceIdentifier,DBInstanceStatus,Engine]"
```

> [!warning] Límite del emulador
> El emulador gestiona el ciclo de vida de la instancia, pero no arranca el motor PostgreSQL real (eso requiere el socket de Docker, que no montamos por seguridad). Se practica la administración, no las consultas SQL.

### 7. Verifica

```powershell
.\labs\05-bases-de-datos\verify-lab05.ps1
```

### 8. Limpia

```powershell
aws dynamodb delete-table --table-name nimbus-metrics
aws rds delete-db-instance --db-instance-identifier nimbus-db --skip-final-snapshot
$backupArn = aws dynamodb list-backups --query "BackupSummaries[?TableName=='nimbus-metrics'].BackupArn | [0]" --output text
aws dynamodb delete-backup --backup-arn $backupArn
```

El backup sobrevive al borrado de la tabla: hay que eliminarlo aparte.

## Entregable

Pega al tutor:

1. La salida de `verify-lab05.ps1`.
2. La salida de la consulta por GSI y de `describe-db-instances`.
3. Explica en dos o tres frases: qué diferencia `pk`/`sk` de un GSI, cuándo elegirías DynamoDB en vez de RDS y qué gestiona AWS en cada una.

## Criterios de aceptación

- Tabla `nimbus-metrics` ACTIVE con GSI `por-cliente` y dos ítems.
- Backup de la tabla disponible.
- Instancia RDS `nimbus-db` en estado `available`.
- El verificador termina con todos los criterios en PASS.

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación funcional (verify-lab05.ps1 completo en PASS) | 40 |
| Buenas prácticas (modelo de datos pensado, backup, limpieza, contraseña solo ficticia) | 25 |
| Explicación conceptual (clave compuesta, GSI, DynamoDB vs RDS) | 20 |
| Documentación (evidencia y comandos reproducibles) | 15 |

Para aprobar: 70 o más.

---

> Conexiones: [[AWS Skill constructor]] · [[labs/04-almacenamiento/README|Lab 4]] · [[tutor/README|Tutor AWS]]
