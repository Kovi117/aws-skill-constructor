---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/02-computo
---
# Lab 2: cómputo en la nube (EC2 vs Lambda)

- Módulos del curso: Compute in the Cloud (2) y Exploring Compute Services (3).
- Objetivo de aprendizaje: comparar los dos modelos de cómputo, máquina virtual (EC2) y serverless (Lambda), y saber cuándo elegir cada uno.
- Duración estimada: 60 a 90 minutos.
- Requisitos: Lab 0 aprobado. Este lab usa el AWS Emulator oficial, que sí ejecuta funciones Lambda. Floci requiere el socket de Docker para ejecutar Lambda y no se monta por seguridad.

## Escenario

Nimbus Metrics tiene un servicio interno heredado que asume un servidor completo (lo migrarás a EC2) y un procesador de reportes que debe escalar desde cero y cobrar solo cuando se usa (lo harás con Lambda). Levantas ambos, los comparas y decides.

## Conceptos antes de tocar comandos

- **EC2** es un servidor alquilado: eliges imagen (AMI), tipo, red y seguridad; tú parcheas el sistema operativo y escalas. Pagas mientras la instancia existe.
- **Lambda** es una función: subes código, AWS gestiona servidores y escalado por evento. Pagas por invocación y milisegundos.
- **Responsabilidad compartida**: en EC2 gestionas el sistema operativo, el runtime y la app; en Lambda solo el código y su configuración.
- **Región**: el cómputo es regional, a diferencia de IAM (global).

## Pasos

### 1. Carga el entorno

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
. .\scripts\use-aws-emulator.ps1
```

### 2. Parte A: una máquina virtual con EC2

```powershell
aws ec2 describe-vpcs --query "Vpcs[].VpcId"
aws ec2 create-security-group --group-name nimbus-web-sg --description "HTTP de laboratorio"
aws ec2 authorize-security-group-ingress --group-name nimbus-web-sg --protocol tcp --port 80 --cidr 0.0.0.0/0
$instanceId = aws ec2 run-instances --image-id ami-0123456789abcdef0 --instance-type t3.micro --security-groups nimbus-web-sg --tag-specifications "ResourceType=instance,Tags=[{Key=Project,Value=Nimbus}]" --query "Instances[].InstanceId" --output text
aws ec2 describe-instances --query "Reservations[].Instances[].[InstanceId,State.Name,InstanceType]"
```

Entiende lo que hiciste: creaste un servidor virtual, le abriste el puerto 80 y lo etiquetaste. La AMI aquí es simulada: el emulador no ejecuta un sistema operativo real.

### 3. Parte B: una función serverless con Lambda

```powershell
$dir = "$env:TEMP\lab02"
New-Item -ItemType Directory -Force $dir | Out-Null
$trust = '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"lambda.amazonaws.com"},"Action":"sts:AssumeRole"}]}'
$trust | Set-Content -Encoding ascii "$dir\trust.json"
$roleArn = aws iam create-role --role-name lab02-lambda-role --assume-role-policy-document "file://$($dir -replace '\\','/')/trust.json" --query Role.Arn --output text

@'
def handler(event, context):
    return {"statusCode": 200, "body": "hola desde lambda"}
'@ | Set-Content "$dir\index.py"
Compress-Archive -Path "$dir\index.py" -DestinationPath "$dir\function.zip" -Force

aws lambda create-function --function-name nimbus-hello --runtime python3.12 --role $roleArn --handler index.handler --zip-file "fileb://$($dir -replace '\\','/')/function.zip"

'{}' | Set-Content "$dir\payload.json"
aws lambda invoke --function-name nimbus-hello --payload "fileb://$($dir -replace '\\','/')/payload.json" "$dir\out.json" --cli-binary-format raw-in-base64-out
Get-Content "$dir\out.json"
```

La función corrio de verdad: el archivo de salida contiene el JSON que devuelve tu handler.

### 4. Compara antes de verificar

| Pregunta | EC2 | Lambda |
|---|---|---|
| Quién administra el sistema operativo | Tú | AWS |
| Escalado | Manual o auto scaling | Automático por evento |
| Costo | Por tiempo encendido | Por invocación y duración |
| Buen caso de uso | Servicio heredado permanente | Procesos por evento, de baja frecuencia |

### 5. Verifica

```powershell
.\labs\02-computo\verify-lab02.ps1
```

### 6. Limpia

```powershell
aws ec2 terminate-instances --instance-ids $instanceId
aws ec2 delete-security-group --group-name nimbus-web-sg
aws lambda delete-function --function-name nimbus-hello
aws iam delete-role --role-name lab02-lambda-role
```

## Entregable

Pega al tutor:

1. La salida de `verify-lab02.ps1`.
2. La salida de `Get-Content "$dir\out.json"`.
3. Explica en dos o tres frases cuándo elegirías EC2 y cuándo Lambda, y qué parte del stack gestiona AWS en cada caso.

## Criterios de aceptación

- Instancia EC2 en ejecución con tag `Project=Nimbus` y security group con el puerto 80 abierto.
- Función Lambda `nimbus-hello` creada e invocada con éxito.
- El verificador termina con todos los criterios en PASS.

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación funcional (verify-lab02.ps1 completo en PASS) | 40 |
| Buenas prácticas (tags, SG acotado al puerto necesario, limpieza de recursos) | 25 |
| Explicación conceptual (EC2 vs Lambda, responsabilidad compartida) | 20 |
| Documentación (evidencia y comparación) | 15 |

Para aprobar: 70 o más.

---

> Conexiones: [[AWS Skill constructor]] · [[labs/01-fundaciones/README|Lab 1]] · [[tutor/README|Tutor AWS]]
