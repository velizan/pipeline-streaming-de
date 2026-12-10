# Plataforma de Data Engineering en Streaming (AWS + Terraform + LocalStack)

Plataforma de ingeniería de datos diseñada bajo principios de **DataOps** e **Infraestructura como Código (IaC)** para la ingesta y procesamiento de eventos en tiempo real con baja latencia (Amazon Kinesis, Apache Flink y Data Lakehouse en S3).

* **Pre-entrega 1 (Infraestructura Base e IAM Core):**  Esta primera etapa establece los cimientos de gobernanza, aislamiento de red, control de identidades (mínimo privilegio) y gestión de estado remoto sobre los cuales se desplegarán los servicios de streaming y almacenamiento en entregas posteriores. Red privada aislada (VPC, subredes privadas, *S3 Gateway Endpoint*), roles IAM bajo el principio de mínimo privilegio y backend remoto en S3 con bloqueo en DynamoDB.

* **Pre-entrega 2 (Ingesta Real-Time):** Backbone de streaming con **Amazon Kinesis Data Streams** (*Provisioned*), entrega gestionada hacia la capa *Bronze* en S3 mediante **Kinesis Data Firehose**, cifrado KMS, observabilidad con CloudWatch y productor simulado en Python (`boto3`).
---

## Arquitectura Desplegada 

Toda la infraestructura de AWS se emula localmente mediante **LocalStack** (`http://localhost:4566`), utilizando código Terraform estándar y modularizado, listo para ser promovido a entornos productivos (`dev`, `staging`, `prod`).

```text
+-----------------------------------------------------------------------------------+
|                              Entorno Local (Docker)                               |
|                                                                                   |
|  +-----------------------+       put_record / put_records (PartitionKey)          |
|  | Productores Simulados | -----------------------------------------------+       |
|  | - AWS CLI             |                                                |       |
|  | - Python (Boto3)      |                                                v       |
|  +-----------------------+                        +----------------------------+  |
|                                                   | Kinesis Data Stream        |  |
|  +-----------------------+                        | (telemetry-events-dev)     |  |
|  | CloudWatch Alarms     | <--- Métricas -------- | - Modo: PROVISIONED        |  |
|  | - Read/Write Throttle |                        | - Shards: 2 (2 MB/s)       |  |
|  +-----------------------+                        | - Cifrado: KMS             |  |
|                                                   +----------------------------+  |
|                                                                  |                |
|                                                                  v                |
|  +----------------------------------------+       +----------------------------+  |
|  | VPC Privada (10.0.0.0/16)              |       | Kinesis Data Firehose      |  |
|  | - Subredes Privadas (us-east-1a / 1b)  |       | (dev-telemetry-...-firehose|  |
|  | - S3 Gateway Endpoint                  |       | - Buffer: 5 MB / 60 seg    |  |
|  +----------------------------------------+       +----------------------------+  |
|                     |                                            |                |
|                     | Tráfico interno                            | Prefijo        |
|                     v                                            v                |
|  +-----------------------------------------------------------------------------+  |
|  | Amazon S3 — Data Lakehouse (lakehouse-streaming-dev)                        |  |
|  | Capa Bronze: ingesta/year=!{timestamp:yyyy}/month=!{timestamp:MM}/...       |  |
|  +-----------------------------------------------------------------------------+  |
|                                                                                   |
|  Backend Terraform: S3 (tf-state-dev) + DynamoDB (tf-locks)                       |
+-----------------------------------------------------------------------------------+
```

---

## Estructura del Proyecto

El código sigue el patrón de **composición por entornos** y **módulos reutilizables** agnósticos al ambiente:

```text
.
├── .env                          # (Local - ignorado por Git) Token LOCALSTACK_AUTH_TOKEN
├── .gitignore                    # Excluye .env, venv/, .terraform/, *.tfstate*, checkpoints/
├── README.md                     # Documentación técnica, despliegue y evidencias
├── PLAN_OUTPUT.md                # Evidencias de ejecución (plan, apply y VPC endpoint)
├── docker-compose.yml            # Orquestación local (LocalStack, PostgreSQL, Flink)
├── requirements.txt              # Dependencias Python (boto3, terraform-local)
│
├── environments/
│   └── dev/                      # Punto de entrada y estado aislado para desarrollo
│       ├── backend.tf            # Configuración de state remoto en S3 + locking en DynamoDB
│       ├── provider.tf           # Provider AWS (~> 5.0), Terraform >= 1.5.0 y default_tags
│       ├── main.tf               # Instanciación de módulos network, kinesis, identity y S3
│       ├── variables.tf          # Variables tipadas con bloques validation
│       ├── outputs.tf            # Salidas consolidadas del entorno dev
│       ├── terraform.tfvars      # Parámetros concretos del entorno dev
│       └── .terraform.lock.hcl   # Bloqueo de versiones de providers
│
├── modules/                      # Bloques de infraestructura reutilizables
│   ├── network/                  # Capa de red privada aislada (VPC, Subnets, S3 Endpoint)
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   │
│   ├── identity/                 # Capa de seguridad y matriz IAM Core
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   │
│   └── kinesis/                  # Capa de ingesta real-time (KDS, Firehose, KMS, Alarms)
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
│
└── producers/
    └── kinesis_producer.py       # Productor Boto3 de telemetría (batching y conteo de shards)
```

---

## Prerrequisitos

Para reproducir este entorno localmente se requiere:

- **Docker & Docker Compose** (con al menos **8 GB de RAM** asignados en Docker Desktop).
- **Terraform** `>= 1.5.0`.
- **AWS CLI** `v2`.
- **Python** `>= 3.10` (con `pip` y `venv`).
- Cuenta gratuita en [LocalStack](https://app.localstack.cloud) para obtener el `LOCALSTACK_AUTH_TOKEN`.

---

## Guía Paso a Paso de Despliegue

### 1. Configurar variables de entorno y levantar los servicios

Clonar el repositorio y ubicarse en la carpeta raíz. Luego, crear un archivo `.env` con tu token personal de LocalStack:

```bash
echo 'LOCALSTACK_AUTH_TOKEN="tu_token_aqui"' > .env
```

Levantar el stack completo en segundo plano:

```bash
docker compose up -d
```

Verificar que los contenedores (`localstack`, `postgres`, `jobmanager`, `taskmanager`) estén activos y saludables:

```bash
docker compose ps
curl -s http://localhost:4566/_localstack/health
```

### 2. Preparar el entorno Python (`tflocal`) y credenciales dummy de AWS

Crear y activar un entorno virtual en la raíz del proyecto e instalar `terraform-local`:

```bash
python3 -m venv venv
source venv/bin/activate
pip install terraform-local
```

Configurar un perfil de AWS CLI con credenciales ficticias (requerido por Terraform y AWS CLI para firmar peticiones locales):

```bash
aws configure set aws_access_key_id test
aws configure set aws_secret_access_key test
aws configure set region us-east-1
aws configure set output json
```

### 3. Bootstrap del Backend Remoto (S3 + DynamoDB)

Antes de inicializar Terraform, crear **por única vez** en LocalStack el bucket S3 (con versionado) y la tabla DynamoDB para *state locking*:

```bash
# 1. Crear el bucket para almacenar el archivo de estado remoto
aws --endpoint-url=http://localhost:4566 s3 mb s3://tf-state-dev

# 2. Habilitar versionado para proteger el historial del .tfstate
aws --endpoint-url=http://localhost:4566 s3api put-bucket-versioning \
  --bucket tf-state-dev \
  --versioning-configuration Status=Enabled

# 3. Crear la tabla DynamoDB para bloqueo concurrente (clave primaria LockID)
aws --endpoint-url=http://localhost:4566 dynamodb create-table \
  --table-name tf-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST
```

### 4. Inicialización, Validación y Despliegue con Terraform

Ingresar al directorio del entorno `dev` y ejecutar el ciclo completo de IaC mediante `tflocal`:

```bash
cd environments/dev

# 1. Inicializar backend remoto, descargar providers y registrar módulos locales
tflocal init

# 2. Formatear y validar sintaxis/contratos HCL
tflocal fmt -recursive
tflocal validate

# 3. Previsualizar el plan de ejecución (debe proyectar 16 recursos a crear)
tflocal plan

# 4. Aplicar la infraestructura en LocalStack (confirmar con 'yes')
tflocal apply
```

---

## Resumen de Recursos Creados

El despliegue provisiona **16 recursos** organizados en dos módulos desacoplados.

### Módulo `network` (`modules/network/`)

Diseñado para aislar los motores de procesamiento sin exposición a internet ni costos/latencias de *NAT Gateway*:

- **`aws_vpc.data_vpc`**: red virtual privada (`10.0.0.0/16`) con `enable_dns_support` y `enable_dns_hostnames` habilitados.
- **`aws_subnet.private` (x2)**: subredes privadas (`10.0.1.0/24` en `us-east-1a` y `10.0.2.0/24` en `us-east-1b`) con `map_public_ip_on_launch = false` y sin *Internet Gateway*.
- **`aws_route_table.private` (x2) y `aws_route_table_association.private` (x2)**: una tabla de rutas privada independiente por cada subred/zona de disponibilidad.
- **`aws_vpc_endpoint.s3`**: *Gateway Endpoint* (`com.amazonaws.us-east-1.s3`) asociado a ambas tablas de rutas privadas para enrutar el tráfico hacia el Data Lake de forma interna.

### Módulo `identity` (`modules/identity/`)

Implementa el principio de mínimo privilegio y la separación estricta entre *Data Plane* y *Control Plane*:

- **`aws_iam_role.streaming_execution`**: rol de ejecución asumible por Apache Flink (`kinesisanalytics.amazonaws.com`) y AWS Lambda (`lambda.amazonaws.com`).
- **`aws_iam_policy.s3_lakehouse_access`**: permite `s3:ListBucket` (condicionado al prefijo autorizado) y `s3:GetObject` / `s3:PutObject` exclusivamente sobre `arn:aws:s3:::<bucket>/<prefix>*`.
- **`aws_iam_policy.flink_kinesis_consumer`**: política para consumo avanzado de Kinesis Data Streams (`GetRecords`, `GetShardIterator`, `DescribeStream`, `ListShards`), *Enhanced Fan-Out* (`SubscribeToShard`, `DescribeStreamConsumer`) y descifrado KMS (`kms:Decrypt`, `kms:GenerateDataKey` condicionado a `kms:ViaService`).
- **`aws_iam_role.control_plane_audit` y `aws_iam_policy.control_plane_readonly`**: rol de auditoría con *Trust Policy* vinculada dinámicamente al `account_id` actual y política personalizada limitada a metadatos de lectura (`iam:Get*`, `iam:List*`, `ec2:Describe*`, `s3:GetBucket*`, `kinesis:ListStreams`), bloqueando cualquier acceso a datos de negocio.

### Módulo de Ingesta Real-Time (`modules/kinesis`)
* **Diseño de Capacidad (Shards):** Para soportar un *throughput* objetivo de entrada de **2 MB/s** en modo `PROVISIONED` (donde cada shard admite hasta **1 MB/s** o **1.000 registros/s** de escritura y **2 MB/s** de lectura), se dimensionó el stream `telemetry-events-dev` con **`shard_count = 2`**, alcanzando **2 MB/s** (2.000 reg/s) de ingesta agregada y **4 MB/s** de salida.
* **Seguridad y Observabilidad:** Cifrado en reposo mediante clave dedicada de **AWS KMS** (`aws_kms_key`), métricas habilitadas a nivel de shard (`IncomingBytes`, `IncomingRecords`, `WriteProvisionedThroughputExceeded`, `ReadProvisionedThroughputExceeded`, `IteratorAgeMilliseconds`) y alarmas de **CloudWatch** para detectar saturación (*throttling*).
* **Entrega a S3 (Capa Bronze):** **Kinesis Data Firehose** (`dev-telemetry-events-dev-firehose`) conectado al stream como origen y volcando lotes hacia `s3://lakehouse-streaming-dev/ingesta/` con *buffering* de `5 MB` o `60 segundos`.

---

## Verificación y Evidencias

Una vez finalizado `tflocal apply`, se pueden validar los recursos desplegados con los siguientes comandos:

```bash
# 1. Consultar los outputs exportados por el entorno dev
tflocal output

# 2. Verificar que el S3 Gateway Endpoint esté disponible y asociado a las 2 Route Tables
aws --endpoint-url=http://localhost:4566 ec2 describe-vpc-endpoints --no-cli-pager

# 3. Comprobar que el archivo de estado remoto se haya guardado en S3
aws --endpoint-url=http://localhost:4566 s3 ls s3://tf-state-dev/dev/
```

Las salidas completas de `tflocal plan`, `tflocal apply` y `describe-vpc-endpoints` se encuentran documentadas en [`PLAN_OUTPUT.md`](./PLAN_OUTPUT.md).

---

## Validación de Ingesta Real-Time (Pre-entrega 2)

### 1. Prueba unitaria de evento mediante AWS CLI
Comando ejecutado para enviar un registro de prueba al stream `telemetry-events-dev` utilizando una *Partition Key* explícita:

```bash
aws --endpoint-url=http://localhost:4566 kinesis put-record \
  --stream-name telemetry-events-dev \
  --partition-key "user-001" \
  --cli-binary-format raw-in-base64-out \
  --data '{"event_id":"test-1","user_id":"user-001","action":"login","ts":"2026-12-09T20:55:00Z"}'
```

**Salida obtenida:**
```json
{
    "ShardId": "shardId-000000000000",
    "SequenceNumber": "49680994581010805175347989393684645644029860963789307906",
    "EncryptionType": "KMS"
}
```

### 2. Prueba de ingesta por lotes y distribución por `ShardId` (Python Boto3)
Se ejecutó el productor simulado `producers/kinesis_producer.py` enviando **100 eventos** de telemetría de sensores mediante `put_records`, distribuidos entre **25 claves de partición distintas** (`user-001` a `user-025`) para evaluar el balanceo mediante hash MD5 y verificar la ausencia de *hot shards*:

```bash
python3 producers/kinesis_producer.py
```

**Salida en consola:**
```text
Stream destino: telemetry-events-dev
Registros enviados exitosamente: 100/100 (Fallidos: 0)
Claves de partición distintas utilizadas: 25 (user-001 .. user-025)
```

| ShardId | Registros Recibidos | Porcentaje (%) |
| :--- | :---: | :---: |
| `shardId-000000000000` | 60 | 60.0% |
| `shardId-000000000001` | 40 | 40.0% |
| **Total** | **100** | **100.0%** |

### 3. Verificación de entrega de Firehose en S3
Tras cumplirse el intervalo de *buffering* (`60 segundos`), se verificó la persistencia de los archivos generados por Kinesis Data Firehose dentro del bucket `lakehouse-streaming-dev` bajo el prefijo `ingesta/`:

```bash
aws --endpoint-url=http://localhost:4566 s3 ls s3://lakehouse-streaming-dev/ingesta/ --recursive
```

**Salida obtenida:**
```text
2026-12-10 00:35:00         87 ingesta/year=!{timestamp:yyyy}/month=!{timestamp:MM}/day=!{timestamp:dd}/2026/12/10/00/dev-telemetry-events-dev-firehose-2026-12-10-00-35-00-05312d35-a567-40b9-9c31-e2ab863e82ad
```

> **Nota técnica sobre el prefijo en LocalStack:** En AWS real, Firehose interpola las expresiones dinámicas `!{timestamp:yyyy}`, `!{timestamp:MM}` y `!{timestamp:dd}` en tiempo de entrega. El emulador de Firehose en LocalStack (plan gratuito) conserva el prefijo personalizado de forma literal y concatena automáticamente la estructura temporal UTC (`YYYY/MM/DD/HH/`), confirmando la correcta integración entre Terraform, Kinesis, Firehose y S3.

---

## Verificación General y Limpieza del Entorno

### Comandos adicionales de comprobación
```bash
# Outputs consolidados de Terraform
cd environments/dev && tflocal output

# Verificar S3 Gateway Endpoint
aws --endpoint-url=http://localhost:4566 ec2 describe-vpc-endpoints --no-cli-pager

# Verificar estado del stream de Kinesis y delivery stream de Firehose
aws --endpoint-url=http://localhost:4566 kinesis describe-stream-summary --stream-name telemetry-events-dev
aws --endpoint-url=http://localhost:4566 firehose list-delivery-streams
```

Las salidas completas de la infraestructura base (`tflocal plan`, `tflocal apply` y `describe-vpc-endpoints`) se encuentran documentadas en [PLAN_OUTPUT.md](./PLAN_OUTPUT.md).

### Destruir la infraestructura y detener contenedores
```bash
cd environments/dev
tflocal destroy

cd ../..
docker compose down
```
