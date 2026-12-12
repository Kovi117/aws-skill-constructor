---
tags:
  - project/aws-skill-constructor
  - docs/examen
  - exam/midterm
---
# Examen medio (módulos 1 a 7)

- Cubre: Introduction to the Cloud, Compute, Exploring Compute Services, Going Global, Networking, Storage y Databases.
- Estructura: 10 preguntas conceptuales (50 puntos) y un reto práctico con verificador (50 puntos).
- Aprobado: 70 o más.
- Regla: responde cada pregunta antes de abrir su respuesta plegada.

## Parte 1: preguntas (5 puntos cada una)

**1.** ¿Qué significa "elasticidad" en la nube?

a) Que los servidores nunca fallan. b) Que los recursos se ajustan a la demanda. c) Que el precio es fijo. d) Que los datos se replican en todas las regiones.

<details><summary>Respuesta</summary>

**b.** Elasticidad es ajustar capacidad hacia arriba o abajo según la demanda; la fiabilidad (no fallar) es otra propiedad.

</details>

**2.** ¿Cuál de estos servicios es global y cuál regional: IAM o S3?

a) Ambos son globales. b) Ambos son regionales. c) IAM es global y S3 regional. d) IAM regional y S3 global.

<details><summary>Respuesta</summary>

**c.** IAM no tiene región; un bucket de S3 vive en una región, aunque su nombre sea único a nivel global.

</details>

**3.** ¿Para qué sirve una zona de disponibilidad (AZ)?

a) Para separar la facturación por país. b) Para aislar fallos dentro de una región. c) Para cifrar datos. d) Para acelerar la CDN.

<details><summary>Respuesta</summary>

**b.** Una región agrupa varias AZ, cada una con infraestructura separada; distribuir recursos entre AZ da alta disponibilidad.

</details>

**4.** ¿Qué modelo de cómputo cobra solo cuando el código se ejecuta?

a) EC2 On-Demand. b) Instancias reservadas. c) Lambda. d) Dedicated Hosts.

<details><summary>Respuesta</summary>

**c.** Lambda cobra por invocación y milisegundos de ejecución; EC2 cobra mientras la instancia existe.

</details>

**5.** ¿Qué es una VPC?

a) Un tipo de bucket. b) Una red virtual aislada dentro de AWS. c) Un servicio de bases de datos. d) Un rol de IAM.

<details><summary>Respuesta</summary>

**b.** VPC (Virtual Private Cloud) es una red aislada, con subredes, rutas y firewalls.

</details>

**6.** ¿Para qué sirve un GSI en DynamoDB?

a) Para cifrar la tabla. b) Para consultar por una clave distinta de la principal. c) Para hacer backups automáticos. d) Para limitar el tamaño de la tabla.

<details><summary>Respuesta</summary>

**b.** Un índice secundario global mantiene otra combinación de claves para consultar por otro atributo.

</details>

**7.** ¿Cuál es la diferencia central entre RDS y DynamoDB?

a) RDS es NoSQL y DynamoDB relacional. b) RDS es relacional administrado y DynamoDB clave-valor/documento. c) Los dos son siempre serverless. d) Ninguno escala.

<details><summary>Respuesta</summary>

**b.** RDS administra motores SQL (PostgreSQL, MySQL...); DynamoDB es NoSQL gestionada y serverless.

</details>

**8.** ¿Qué ocurre al borrar un objeto en un bucket con versionado?

a) Se destruyen todas las versiones. b) Se crea un delete marker y la versión anterior sigue recuperable. c) Se desactiva el versionado. d) Se mueve a Glacier.

<details><summary>Respuesta</summary>

**b.** El borrado marca la versión como eliminada sin destruir el historial.

</details>

**9.** En EC2, ¿qué gestiona AWS y qué gestionas tú?

a) AWS gestiona el sistema operativo y tú la electricidad. b) AWS la infraestructura física y la virtualización; tú el SO, parches y aplicación. c) Tú la red física. d) AWS tu código.

<details><summary>Respuesta</summary>

**b.** Es el modelo de responsabilidad compartida aplicado a una instancia.

</details>

**10.** ¿Qué hace que una subred sea "pública"?

a) Que tenga security group. b) Que su tabla de rutas tenga 0.0.0.0/0 hacia un Internet Gateway. c) Que esté en otra región. d) Que tenga NACL abierta.

<details><summary>Respuesta</summary>

**b.** Sin ruta al IGW no hay salida a internet, aunque haya firewall abierto.

</details>

## Parte 2: reto práctico (50 puntos, 45 minutos)

Nimbus abre su entorno de staging. Créalo completo en el emulador oficial:

```powershell
. .\scripts\use-aws-emulator.ps1
$bucket = "nimbus-staging-examen"
aws s3 mb s3://$bucket
aws s3api put-bucket-versioning --bucket $bucket --versioning-configuration Status=Enabled
aws dynamodb create-table --table-name nimbus-staging-pedidos --attribute-definitions AttributeName=pk,AttributeType=S AttributeName=sk,AttributeType=S --key-schema AttributeName=pk,KeyType=HASH AttributeName=sk,KeyType=RANGE --billing-mode PAY_PER_REQUEST
aws dynamodb wait table-exists --table-name nimbus-staging-pedidos
$sgId = aws ec2 create-security-group --group-name nimbus-staging-sg --description "Examen medio" --query GroupId --output text
aws ec2 authorize-security-group-ingress --group-id $sgId --protocol tcp --port 443 --cidr 10.0.0.0/16
aws ec2 run-instances --image-id ami-0123456789abcdef0 --instance-type t3.micro --security-group-ids $sgId --tag-specifications "ResourceType=instance,Tags=[{Key=Entorno,Value=staging}]" --query "Instances[].InstanceId" --output text
```

Después:

```powershell
.\labs\examen-medio\verify-examen-medio.ps1
```

El verificador puntúa el reto: 4 comprobaciones, 12.5 puntos cada una.

## Calificación

- Preguntas: 50 puntos (el tutor corrige tus respuestas).
- Reto: 50 puntos (el verificador da la evidencia; el tutor confirma).
- Total 100; aprobado con 70.

## Entregable

Pega al tutor tus 10 respuestas y la salida del verificador.

## Limpieza

```powershell
aws s3 rb s3://nimbus-staging-examen --force
aws dynamodb delete-table --table-name nimbus-staging-pedidos
aws ec2 terminate-instances --instance-ids <id>
aws ec2 delete-security-group --group-id $sgId
```

---

> Conexiones: [[AWS Skill constructor]] · [[labs/07-seguridad/README|Lab 7]] · [[tutor/README|Tutor AWS]]
