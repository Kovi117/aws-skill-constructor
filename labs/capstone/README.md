---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/capstone
---
# Capstone: plataforma de pedidos de Nimbus (Well-Architected)

- Módulos del curso: Well-Architected Solutions (13) y repaso de todo lo anterior.
- Objetivo de aprendizaje: integrar cómputo, mensajería, datos, seguridad y monitoreo en una mini aplicación event-driven, y justificarla con los seis pilares del Well-Architected Framework.
- Duración estimada: 2 a 3 horas.
- Requisitos: Labs 0 a 9 y examen medio. Entorno del AWS Emulator oficial cargado.

## Escenario

Nimbus recibe pedidos por una cola. Cada pedido debe procesarse sin perder ninguno, guardarse y emitir un evento para los sistemas interesados. Es la primera versión "de verdad" de la plataforma y dirección quiere el informe de arquitectura al lado.

```
SQS nimbus-pedidos-cola -> Lambda nimbus-procesador -> DynamoDB nimbus-pedidos
                                                     -> SNS nimbus-eventos
```

## Pasos

### 1. Entorno y datos

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
. .\scripts\use-aws-emulator.ps1
$dir = "$env:TEMP\capstone"
New-Item -ItemType Directory -Force $dir | Out-Null
aws dynamodb create-table --table-name nimbus-pedidos --attribute-definitions AttributeName=pedido_id,AttributeType=S --key-schema AttributeName=pedido_id,KeyType=HASH --billing-mode PAY_PER_REQUEST
aws dynamodb wait table-exists --table-name nimbus-pedidos
$topic = aws sns create-topic --name nimbus-eventos --query TopicArn --output text
$queue = aws sqs create-queue --queue-name nimbus-pedidos-cola --query QueueUrl --output text
$qarn = aws sqs get-queue-attributes --queue-url $queue --attribute-names QueueArn --query "Attributes.QueueArn" --output text
```

### 2. Rol con permisos mínimos

```powershell
$trust = '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"lambda.amazonaws.com"},"Action":"sts:AssumeRole"}]}'
$trust | Set-Content -Encoding ascii "$dir\trust.json"
$roleArn = aws iam create-role --role-name nimbus-procesador-rol --assume-role-policy-document "file://$($dir -replace '\\','/')/trust.json" --query Role.Arn --output text
$account = aws sts get-caller-identity --query Account --output text
$perm = @"
{"Version":"2012-10-17","Statement":[
  {"Effect":"Allow","Action":"dynamodb:PutItem","Resource":"arn:aws:dynamodb:us-east-1:${account}:table/nimbus-pedidos"},
  {"Effect":"Allow","Action":"sns:Publish","Resource":"$topic"},
  {"Effect":"Allow","Action":["sqs:ReceiveMessage","sqs:DeleteMessage","sqs:GetQueueAttributes"],"Resource":"$qarn"}
]}
"@
$perm | Set-Content -Encoding ascii "$dir\perm.json"
$procArn = aws iam create-policy --policy-name nimbus-procesador-politica --policy-document "file://$($dir -replace '\\','/')/perm.json" --query Policy.Arn --output text
aws iam attach-role-policy --role-name nimbus-procesador-rol --policy-arn $procArn
```

Cada permiso se limita a su recurso: la tabla, el topic y la cola. `Resource: "*"` solo se usa cuando la acción no admite un ARN concreto, y se documenta por qué.

## 3. La función

```powershell
@'
import json, os, boto3

def handler(event, context):
    ddb = boto3.client("dynamodb")
    sns = boto3.client("sns")
    for record in event["Records"]:
        pedido = json.loads(record["body"])
        ddb.put_item(
            TableName="nimbus-pedidos",
            Item={
                "pedido_id": {"S": pedido["pedido_id"]},
                "cliente": {"S": pedido["cliente"]},
                "total": {"N": str(pedido["total"])},
            },
        )
        sns.publish(TopicArn=os.environ["TOPIC_ARN"], Message=json.dumps(pedido))
    return {"procesados": len(event["Records"])}
'@ | Set-Content "$dir\index.py"
Compress-Archive -Path "$dir\index.py" -DestinationPath "$dir\function.zip" -Force
aws lambda create-function --function-name nimbus-procesador --runtime python3.12 --role $roleArn --handler index.handler --zip-file "fileb://$($dir -replace '\\','/')/function.zip" --environment "Variables={AWS_ENDPOINT_URL=https://127.0.0.1:9297,AWS_CA_BUNDLE=/home/emulator/.aws/emulator/9297/ca.pem,TOPIC_ARN=$topic}"
```

> [!note] Por qué esas variables
> La función corre dentro del contenedor del emulador: `AWS_ENDPOINT_URL` la hace hablar con el emulador (no con AWS real) y `AWS_CA_BUNDLE` confía en su certificado. `TOPIC_ARN` le da el tema donde publicar.

### 4. Conecta la cola a la función

```powershell
aws lambda create-event-source-mapping --function-name nimbus-procesador --event-source-arn $qarn --batch-size 1 --query UUID
```

### 5. Genera pedidos

```powershell
'{"pedido_id":"P-1","cliente":"acme","total":120}' | Set-Content -Encoding ascii "$dir\p1.json"
'{"pedido_id":"P-2","cliente":"globex","total":80}' | Set-Content -Encoding ascii "$dir\p2.json"
aws sqs send-message --queue-url $queue --message-body "file://$($dir -replace '\\','/')/p1.json"
aws sqs send-message --queue-url $queue --message-body "file://$($dir -replace '\\','/')/p2.json"
Start-Sleep -Seconds 6
aws dynamodb scan --table-name nimbus-pedidos --query "Items[].[pedido_id.S,total.N]"
```

> [!note] Tramo SNS
> La función publica el evento en SNS, pero el emulador no permite observarlo: la entrega del evento queda como no probada en este entorno.

> [!warning] El cuerpo va en archivo
> PowerShell 5.1 altera las comillas dobles al pasar JSON a programas nativos, y la Lambda recibiría un JSON inválido. Por eso `--message-body` apunta a un archivo con `file://`.

### 6. Verifica

```powershell
.\labs\capstone\verify-capstone.ps1
```

### 7. Informe Well-Architected

Crea `labs\capstone\informe-well-architected.md` con una sección por pilar y una decisión concreta del capstone en cada una:

| Pilar | Pregunta |
|---|---|
| Excelencia operativa | ¿Cómo despliegas, verificas y revertirías? |
| Seguridad | ¿Qué hace el rol de mínimo privilegio? ¿Qué queda abierto? |
| Fiabilidad | ¿Qué pasa si Lambda falla con un mensaje? ¿Hay reintentos o DLQ? |
| Eficiencia del rendimiento | ¿Por qué cola y batch de 1? |
| Optimización de costos | ¿Qué pagas en este diseño y qué sería gratis o más barato? |
| Sostenibilidad | ¿Qué evitas mantener encendido? |

### 8. Limpia

```powershell
$uuid = aws lambda list-event-source-mappings --function-name nimbus-procesador --query "EventSourceMappings[0].UUID" --output text
aws lambda delete-event-source-mapping --uuid $uuid
aws lambda delete-function --function-name nimbus-procesador
aws iam detach-role-policy --role-name nimbus-procesador-rol --policy-arn $procArn
aws iam delete-policy --policy-arn $procArn
aws iam delete-role --role-name nimbus-procesador-rol
aws dynamodb delete-table --table-name nimbus-pedidos
aws sns delete-topic --topic-arn $topic
aws sqs delete-queue --queue-url $queue
```

## Entregable

1. La salida de `verify-capstone.ps1`.
2. `informe-well-architected.md` con los seis pilares.
3. Una frase por decisión de diseño que tomarías distinto en producción (por ejemplo DLQ, cifrado, observabilidad).

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación funcional (verify-capstone.ps1 completo en PASS) | 40 |
| Buenas prácticas (mínimo privilegio, idempotencia, manejo de fallos, limpieza) | 25 |
| Explicación conceptual (los seis pilares aplicados) | 20 |
| Documentación (informe y diagrama) | 15 |

Para aprobar: 70 o más.

---

> Conexiones: [[AWS Skill constructor]] · [[labs/09-costos/README|Lab 9]] · [[tutor/README|Tutor AWS]]
