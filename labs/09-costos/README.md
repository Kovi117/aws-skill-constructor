---
tags:
  - project/aws-skill-constructor
  - docs/lab
  - lab/09-costos
---
# Lab 9: costos y decisión de migración

- Módulos del curso: Pricing and Support (11) y Migrating to the AWS Cloud (12).
- Objetivo de aprendizaje: estimar el costo mensual de la plataforma Nimbus y decidir, componente a componente, cómo migrarla a AWS.
- Duración estimada: 60 a 90 minutos.
- Requisitos: Labs 0 a 8 hechos (usarás el inventario de lo construido). No necesita emuladores: es un lab de análisis.

## Escenario

Dirección pide dos números y una decisión: cuánto cuesta Nimbus al mes en AWS, qué escenario conviene (todo en servidores vs serverless) y qué estrategia de migración se aplica a cada componente que hoy vive on-premise.

## Conceptos antes de calcular

- **Pay-as-you-go**: pagas por uso. Frente a ello: capacidad reservada (más barata si es constante) y spot (más barata, interrupciones posibles).
- **TCO (total cost of ownership)**: no es solo la factura de AWS; incluye servidores, licencias, personas que los mantienen, energía y espacio. Comparar factura contra factura es comparar mal.
- **Free Tier**: límites gratuitos mensuales por servicio; caduca o tiene condiciones. Vigílalo.
- **Calculadora de precios**: https://calculator.aws estima con precios públicos; los precios cambian, anota la fecha de consulta.
- **Las 7 Rs de migración**:
  - `rehost`: mover tal cual (servidor a EC2).
  - `replatform`: cambiar algo sin rediseñar (PostgreSQL propio a RDS).
  - `repurchase`: pasar a un producto SaaS.
  - `refactor`: rediseñar la arquitectura (Lambda + DynamoDB).
  - `relocate`: mover a otra plataforma sin tocar el código (contenedores a EKS).
  - `retain`: quedarse donde está, por ahora.
  - `retire`: apagar lo que ya no se usa.
- **Servicios de migración**: DMS para bases de datos, Snowball para mover petabytes en físico, Application Migration Service para servidores.

## Pasos

### 1. Inventario

Lista lo construido en los labs: instancia EC2, función Lambda, buckets S3, tabla DynamoDB, instancia RDS, CloudTrail, métricas y logs de CloudWatch.

### 2. Estimación

Abre https://calculator.aws (o usa las páginas de precios de AWS), elige us-east-1 y anota cada precio con su fecha. No inventes precios: si no lo encuentras, escribe el supuesto.

### 3. Entrega

```powershell
Copy-Item .\labs\09-costos\plantilla-entrega.md .\labs\09-costos\entrega.md
```

Rellena `entrega.md`: al menos 6 filas de costos, subtotal, dos escenarios comparados, al menos 4 componentes mapeados a una de las 7 Rs y tus supuestos.

### 4. Verifica

```powershell
.\labs\09-costos\verify-lab09.ps1
```

Comprueba que la entrega está completa y bien formada, no que los números sean correctos: eso lo evalúa el tutor con la rúbrica.

## Entregable

`labs/09-costos/entrega.md` completo, pegado al tutor junto con la salida del verificador.

## Criterios de aceptación

- Tabla con 6 o más recursos y subtotal mensual en USD.
- Escenarios A y B con su cifra y recomendación.
- 4 o más componentes con estrategia de las 7 Rs justificada.
- Supuestos escritos (región, fecha de consulta de precios, qué quedó fuera).
- El verificador termina con todos los criterios en PASS.

## Rúbrica (100 puntos)

| Criterio | Puntos |
|---|---|
| Verificación de estructura (verify-lab09.ps1 completo en PASS) | 40 |
| Realismo de la estimación (precios consultados, supuestos coherentes, escenarios comparables) | 25 |
| Decisión de migración (cada R elegida encaja con el componente y su razón) | 20 |
| Documentación (fecha, fuente de precios, qué no se incluyó) | 15 |

Para aprobar: 70 o más.

---

> Conexiones: [[AWS Skill constructor]] · [[labs/08-operacion/README|Lab 8]] · [[tutor/README|Tutor AWS]]
