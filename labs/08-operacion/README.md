---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/08-operacion
---
# Lab 8: operación y monitoreo (CloudWatch y SNS)

- Módulo del curso: Monitoring, Compliance, and Governance in the AWS Cloud (10).
- Objetivo de aprendizaje: observar un sistema con métricas y logs, alertar con una alarma y distribuir la alerta con SNS y SQS.
- Duración estimada: 60 a 90 minutos.
- Requisitos: Lab 0 aprobado, entorno del AWS Emulator oficial cargado.

## Escenario

Nimbus Metrics no puede enterarse de las caídas por Twitter. Necesita: métrica de latencia de la aplicación, una alarma que se dispare por encima de un umbral, un tema SNS para el aviso y una cola SQS para el equipo de guardia. Además, los logs de la aplicación deben quedar centralizados.

## Conceptos antes de tocar comandos

- **CloudWatch métricas**: series temporales (namespace, nombre, dimensiones). Las custom se publican con `put-metric-data`.
- **Alarma**: evalúa una métrica contra un umbral en periodos. Estados: OK, ALARM, INSUFFICIENT_DATA.
- **SNS**: pub/sub. Un *topic* recibe publicaciones y las reparte a sus suscriptores (SQS, email, Lambda...).
- **SQS**: cola de mensajes para desacoplar productor y consumidor.
- **CloudWatch Logs**: grupos, streams y eventos; el historial de lo que dijo la aplicación.
- **Observabilidad**: métricas (números), logs (texto) y trazas (recorrido). Este lab cubre las dos primeras.

## Pasos

### 1. Carga el entorno

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
. .\scripts\use-aws-emulator.ps1
```

### 2. Tema, cola y suscripción

```powershell
$topic = aws sns create-topic --name nimbus-alertas --query TopicArn --output text
$queue = aws sqs create-queue --queue-name nimbus-cola --query QueueUrl --output text
$qarn = aws sqs get-queue-attributes --queue-url $queue --attribute-names QueueArn --query "Attributes.QueueArn" --output text
$subArn = aws sns subscribe --topic-arn $topic --protocol sqs --notification-endpoint $qarn --query SubscriptionArn --output text
aws sns list-subscriptions --query "Subscriptions[].[Protocol,Endpoint]"
$queuePolicy = '{"Version":"2012-10-17","Statement":[{"Sid":"PermitirSNS","Effect":"Allow","Principal":{"Service":"sns.amazonaws.com"},"Action":"sqs:SendMessage","Resource":"' + $qarn + '","Condition":{"ArnEquals":{"aws:SourceArn":"' + $topic + '"}}}]}'
@{ Policy = $queuePolicy } | ConvertTo-Json | Set-Content -Encoding ascii "$env:TEMP\queue-attrs.json"
aws sqs set-queue-attributes --queue-url $queue --attributes "file://$($env:TEMP -replace '\\','/')/queue-attrs.json"
aws sqs get-queue-attributes --queue-url $queue --attribute-names Policy --query "Attributes.Policy" --output text
```

En AWS real la suscripción no basta: la cola debe autorizar a `sns.amazonaws.com` a escribir en ella, y la condición `aws:SourceArn` limita la entrega a tu topic (otro topic no podría inyectar mensajes).

> [!warning] Límite del emulador
> El emulador guarda la suscripción y acepta `publish`, pero no entrega el mensaje de SNS a SQS. Se valida la configuración del fanout, no la entrega. El envío directo a SQS sí funciona (paso 5).

### 3. Publica una métrica y consúltala

```powershell
aws cloudwatch put-metric-data --namespace Nimbus/Lab --metric-name Latencia --value 120
aws cloudwatch list-metrics --namespace Nimbus/Lab --query "Metrics[].MetricName"
$start = (Get-Date).AddMinutes(-15).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$end = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
aws cloudwatch get-metric-statistics --namespace Nimbus/Lab --metric-name Latencia --start-time $start --end-time $end --period 60 --statistics Average --query "Datapoints[].[Timestamp,Average]"
```

### 4. Alarma con acción SNS

```powershell
aws cloudwatch put-metric-alarm --alarm-name latencia-alta --metric-name Latencia --namespace Nimbus/Lab --statistic Average --period 60 --threshold 100 --comparison-operator GreaterThanThreshold --evaluation-periods 1 --alarm-actions $topic
aws cloudwatch describe-alarms --query "MetricAlarms[].[AlarmName,StateValue,AlarmActions]"
```

Con 120 por encima del umbral de 100, la alarma pasa a `ALARM`.

### 5. Mensajería directa y logs

```powershell
aws sqs send-message --queue-url $queue --message-body "latencia alta en Nimbus" --query MessageId
aws sqs receive-message --queue-url $queue --max-number-of-messages 1 --query "Messages[].Body"
aws logs create-log-group --log-group-name /nimbus/app
aws logs put-retention-policy --log-group-name /nimbus/app --retention-in-days 7
aws logs create-log-stream --log-group-name /nimbus/app --log-stream-name sesion-1
$ts = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
"[{`"timestamp`":$ts,`"message`":`"Latencia alta detectada`"}]" | Set-Content -Encoding ascii "$env:TEMP\log-events.json"
aws logs put-log-events --log-group-name /nimbus/app --log-stream-name sesion-1 --log-events "file://$($env:TEMP -replace '\\','/')/log-events.json"
aws logs get-log-events --log-group-name /nimbus/app --log-stream-name sesion-1 --query "events[].message"
```

### 6. Verifica

```powershell
.\labs\08-operacion\verify-lab08.ps1
```

### 7. Limpia

```powershell
aws cloudwatch delete-alarms --alarm-names latencia-alta
aws logs delete-log-group --log-group-name /nimbus/app
aws sns unsubscribe --subscription-arn $subArn
aws sns delete-topic --topic-arn $topic
aws sqs delete-queue --queue-url $queue
```

## Entregable

Pega al tutor:

1. La salida de `verify-lab08.ps1`.
2. La salida de `describe-alarms` con el estado de la alarma.
3. Explica en dos o tres frases: diferencia entre métrica, log y traza; qué haría un sistema de guardia real con la alarma; y por qué SNS y SQS van juntos.

## Criterios de aceptación

- Topic SNS `nimbus-alertas` con suscripción SQS a `nimbus-cola` y cola autorizada a SNS.
- Métrica `Latencia` consultable y alarma `latencia-alta` en estado ALARM con acción SNS.
- Grupo de logs `/nimbus/app` con el evento de latencia y retención de 7 días.
- El verificador termina con todos los criterios en PASS.

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación funcional (verify-lab08.ps1 completo en PASS) | 40 |
| Buenas prácticas (alarma con umbral razonable, retención de logs, limpieza) | 25 |
| Explicación conceptual (métrica vs log vs traza, fanout, guardia) | 20 |
| Documentación (evidencia y comandos reproducibles) | 15 |

Para aprobar: 70 o más.

---

> Conexiones: [[AWS Skill constructor]] · [[labs/07-seguridad/README|Lab 7]] · [[tutor/README|Tutor AWS]]
