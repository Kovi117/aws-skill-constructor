---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/03-redes
---
# Lab 3: red privada de la plataforma (VPC)

- Módulo del curso: Networking (5).
- Objetivo de aprendizaje: construir una VPC con subred pública y privada, gateway de internet, tabla de rutas y security group, y entender qué convierte a una subred en "pública".
- Duración estimada: 60 a 90 minutos.
- Requisitos: Lab 0 aprobado, entorno del AWS Emulator oficial cargado.

## Escenario

Nimbus Metrics monta la red donde vivirá su plataforma: el balanceador debe recibir tráfico de internet en la subred pública, y la base de datos debe quedar inaccesible desde fuera en la subred privada.

## Conceptos antes de tocar comandos

- **VPC**: red virtual aislada, por región y por cuenta.
- **CIDR**: `10.0.0.0/16` son 65.536 direcciones; una `/24`, 256.
- **Subred**: división de la VPC en una zona de disponibilidad.
- **Internet Gateway (IGW)**: la puerta hacia internet.
- **Tabla de rutas**: decide a dónde va cada tráfico. Una subred es pública porque su tabla tiene la ruta `0.0.0.0/0` hacia el IGW.
- **Security group**: firewall *stateful* a nivel de recurso. La **NACL** es *stateless* y actúa a nivel de subred.
- **Región**: una VPC vive en una región, a diferencia de IAM, que es global.

## Pasos

### 1. Carga el entorno

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
. .\scripts\use-aws-emulator.ps1
```

### 2. Crea la VPC y las dos subredes

```powershell
$vpc = aws ec2 create-vpc --cidr-block 10.0.0.0/16 --query Vpc.VpcId --output text
$pub = aws ec2 create-subnet --vpc-id $vpc --cidr-block 10.0.1.0/24 --query Subnet.SubnetId --output text
$priv = aws ec2 create-subnet --vpc-id $vpc --cidr-block 10.0.2.0/24 --query Subnet.SubnetId --output text
```

### 3. Conecta la VPC a internet

```powershell
$igw = aws ec2 create-internet-gateway --query InternetGateway.InternetGatewayId --output text
aws ec2 attach-internet-gateway --internet-gateway-id $igw --vpc-id $vpc
```

El IGW existe pero nadie lo usa todavía: falta la tabla de rutas.

### 4. Tabla de rutas pública

```powershell
$rt = aws ec2 create-route-table --vpc-id $vpc --query RouteTable.RouteTableId --output text
aws ec2 create-route --route-table-id $rt --destination-cidr-block 0.0.0.0/0 --gateway-id $igw
$assoc = aws ec2 associate-route-table --route-table-id $rt --subnet-id $pub --query AssociationId --output text
$rtPriv = aws ec2 create-route-table --vpc-id $vpc --query RouteTable.RouteTableId --output text
$assocPriv = aws ec2 associate-route-table --route-table-id $rtPriv --subnet-id $priv --query AssociationId --output text
```

Asociaste la tabla pública solo a la subred pública. La subred privada tiene su propia tabla, sin ruta `0.0.0.0/0`: eso demuestra que es privada y no depende de la tabla principal de la VPC.

### 5. Firewall de la base de datos

```powershell
$sg = aws ec2 create-security-group --group-name nimbus-db-sg --description "Acceso a PostgreSQL desde la subred publica" --vpc-id $vpc --query GroupId --output text
aws ec2 authorize-security-group-ingress --group-id $sg --protocol tcp --port 5432 --cidr 10.0.1.0/24
```

Solo la subred pública puede hablar con PostgreSQL; internet no.

> [!warning] `--group-name` solo vale en la VPC por defecto
> En una VPC propia se usa el ID del grupo (`--group-id`), como en la política de arriba. AWS trata el nombre como exclusivo de la VPC por defecto.

### 6. Inspecciona

```powershell
aws ec2 describe-vpcs --vpc-ids $vpc
aws ec2 describe-subnets --subnet-ids $pub $priv --query "Subnets[].[CidrBlock,AvailabilityZone]"
aws ec2 describe-route-tables --route-table-ids $rt --query "RouteTables[].Routes[].[DestinationCidrBlock,GatewayId]"
```

### 7. Verifica

```powershell
.\labs\03-redes\verify-lab03.ps1
```

### 8. Limpia

```powershell
aws ec2 disassociate-route-table --association-id $assoc
aws ec2 disassociate-route-table --association-id $assocPriv
aws ec2 delete-route --route-table-id $rt --destination-cidr-block 0.0.0.0/0
aws ec2 delete-route-table --route-table-id $rt
aws ec2 delete-route-table --route-table-id $rtPriv
aws ec2 detach-internet-gateway --internet-gateway-id $igw --vpc-id $vpc
aws ec2 delete-internet-gateway --internet-gateway-id $igw
aws ec2 delete-security-group --group-id $sg
aws ec2 delete-subnet --subnet-id $pub
aws ec2 delete-subnet --subnet-id $priv
aws ec2 delete-vpc --vpc-id $vpc
```

Si repites el lab, primero limpia con este bloque y vuelve a empezar: el verificador busca la VPC por su CIDR.

## Entregable

Pega al tutor:

1. La salida de `verify-lab03.ps1`.
2. La salida de `describe-subnets` y de `describe-route-tables`.
3. Explica en dos o tres frases: por qué la subred privada no puede salir a internet, qué diferencia un security group de una NACL y por qué el SG permite 5432 solo desde `10.0.1.0/24`.

## Criterios de aceptación

- VPC `10.0.0.0/16` con subredes `10.0.1.0/24` (pública) y `10.0.2.0/24` (privada).
- IGW adjunto, tabla de rutas con `0.0.0.0/0` hacia el IGW y asociada a la subred pública.
- Security group con 5432 restringido a la subred pública.
- El verificador termina con todos los criterios en PASS.

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación funcional (verify-lab03.ps1 completo en PASS) | 40 |
| Buenas prácticas (CIDR planificado, SG acotado, sin exponer la base de datos, limpieza) | 25 |
| Explicación conceptual (pública vs privada, SG vs NACL) | 20 |
| Documentación (evidencia y comandos reproducibles) | 15 |

Para aprobar: 70 o más.

---

> Conexiones: [[AWS Skill constructor]] · [[labs/02-computo/README|Lab 2]] · [[tutor/README|Tutor AWS]]
