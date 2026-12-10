---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/06-analitica
---
# Lab 6: analítica ligera (S3 + Glue + Athena)

- Módulo del curso: AI/ML and Data Analytics (8).
- Objetivo de aprendizaje: montar un mini data lake y consultar datos con SQL sin administrar ningún servidor.
- Duración estimada: 60 a 90 minutos.
- Requisitos: Lab 0 aprobado, entorno del AWS Emulator oficial cargado.

## Escenario

Nimbus Metrics acumula ventas en archivos CSV dentro de S3. El equipo quiere hacer preguntas sobre esos datos (por cliente, por mes) sin montar una base de datos ni un servidor de consultas. La ruta: datos en S3, metadatos en el catálogo de Glue y SQL con Athena.

## Conceptos antes de tocar comandos

- **Data lake**: guardar los datos crudos en S3, con estructura por prefijos, y darles esquema al consultarlos.
- **Glue Data Catalog**: catálogo de metadatos (bases, tablas, columnas, ubicación de los datos). No guarda los datos.
- **Athena**: consulta SQL serverless directamente sobre S3. Pagas por datos escaneados; un esquema bien particionado abarata las consultas.
- **Separación de planos**: el dato vive en S3, el esquema en Glue, el cómputo en Athena. Cada pieza escala por separado.
- **CSV sin cabecera**: aquí los datos van sin fila de encabezado para que las columnas coincidan exactamente con el esquema. En Athena real se puede omitir la cabecera con una propiedad de tabla.

## Pasos

### 1. Carga el entorno y crea el bucket

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
. .\scripts\use-aws-emulator.ps1
$bucket = "nimbus-athena-lab06"
aws s3 mb s3://$bucket
```

### 2. Sube los datos al data lake

```powershell
@"
1,acme,120
2,globex,80
3,acme,50
"@ | Set-Content "$env:TEMP\ventas.csv"
aws s3 cp "$env:TEMP\ventas.csv" s3://$bucket/ventas/ventas.csv
aws s3 ls s3://$bucket/ventas/
```

### 3. Registra la tabla en el catálogo de Glue

```powershell
aws glue create-database --database-input Name=nimbus-lab06
$table = '{"Name":"ventas","TableType":"EXTERNAL_TABLE","Parameters":{"classification":"csv"},"StorageDescriptor":{"Columns":[{"Name":"pedido","Type":"string"},{"Name":"cliente","Type":"string"},{"Name":"total","Type":"int"}],"Location":"s3://' + $bucket + '/ventas/","InputFormat":"org.apache.hadoop.mapred.TextInputFormat","OutputFormat":"org.apache.hadoop.hive.ql.io.HiveIgnoreKeyTextOutputFormat","SerdeInfo":{"SerializationLibrary":"org.apache.hadoop.hive.serde2.lazy.LazySimpleSerDe","Parameters":{"field.delim":","}}}}'
$table | Set-Content -Encoding ascii "$env:TEMP\glue-table.json"
aws glue create-table --database-name nimbus-lab06 --table-input "file://$($env:TEMP -replace '\\','/')/glue-table.json"
aws glue get-table --database-name nimbus-lab06 --name ventas --query "Table.[Name,StorageDescriptor.Location]"
```

Fíjate: la tabla no contiene datos, solo el mapa (columnas, ubicación, formato).

### 4. Consulta con Athena

```powershell
$q = aws athena start-query-execution --query-string "SELECT cliente, SUM(total) AS total FROM ventas GROUP BY cliente ORDER BY cliente" --query-execution-context Database=nimbus-lab06 --result-configuration OutputLocation=s3://$bucket/results/ --query "QueryExecutionId" --output text
aws athena get-query-execution --query-execution-id $q --query "QueryExecution.Status.State"
aws athena get-query-results --query-execution-id $q --query "ResultSet.Rows[].Data[].VarCharValue"
```

Debes ver `acme` con 170 y `globex` con 80. Los resultados de la consulta se escriben en el prefijo `results/` del bucket.

### 5. Verifica

```powershell
.\labs\06-analitica\verify-lab06.ps1
```

### 6. Limpia

```powershell
aws glue delete-table --database-name nimbus-lab06 --name ventas
aws glue delete-database --name nimbus-lab06
aws s3 rb s3://$bucket --force
```

## Entregable

Pega al tutor:

1. La salida de `verify-lab06.ps1`.
2. La salida de la consulta agregada.
3. Explica en dos o tres frases: qué guarda S3, qué guarda Glue y qué hace Athena; y por qué el mismo dato sirve para varias herramientas.

## Criterios de aceptación

- CSV en `s3://nimbus-athena-lab06/ventas/ventas.csv`.
- Base de datos y tabla `ventas` registradas en Glue con sus columnas.
- Consulta Athena en estado SUCCEEDED con el agregado correcto.
- El verificador termina con todos los criterios en PASS.

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación funcional (verify-lab06.ps1 completo en PASS) | 40 |
| Buenas prácticas (estructura por prefijos, esquema explícito, resultados separados, limpieza) | 25 |
| Explicación conceptual (S3 vs Glue vs Athena, por qué el data lake) | 20 |
| Documentación (evidencia y comandos reproducibles) | 15 |

Para aprobar: 70 o más.

---

> Conexiones: [[AWS Skill constructor]] · [[labs/05-bases-de-datos/README|Lab 5]] · [[tutor/README|Tutor AWS]]
