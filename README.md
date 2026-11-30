# Plataforma de Data Engineering en Streaming (AWS + Terraform + LocalStack)

Plataforma de ingeniería de datos diseñada bajo principios de **DataOps** e **Infraestructura como Código (IaC)** para la ingesta y procesamiento de eventos en tiempo real con baja latencia (Amazon Kinesis, Apache Flink y Data Lakehouse en S3).

> **Estado actual — Pre-entrega 1: Infraestructura Base con Entorno de Desarrollo e IAM Core**
> Esta primera etapa establece los cimientos de gobernanza, aislamiento de red, control de identidades (mínimo privilegio) y gestión de estado remoto sobre los cuales se desplegarán los servicios de streaming y almacenamiento en entregas posteriores.

---

## Arquitectura Desplegada (Pre-entrega 1)

Toda la infraestructura de AWS se emula localmente mediante **LocalStack** (`http://localhost:4566`), utilizando código Terraform estándar y modularizado, listo para ser promovido a entornos productivos (`dev`, `staging`, `prod`).

```text
+-----------------------------------------------------------------------------------+
|                        ENTORNO LOCAL (Docker Compose)                             |
|                                                                                   |
|  +-----------------------------+   +-------------------------------------------+  |
|  |     Backend Remoto IaC      |   |       Data VPC (10.0.0.0/16)              |  |
|  |                             |   |       DNS Support & Hostnames: ON         |  |
|  |  +-----------------------+  |   |                                           |  |
|  |  | S3: tf-state-dev      |  |   |  +-----------------+ +-----------------+  |  |
|  |  | (SSE + Versioning)    |  |   |  | Private Subnet  | | Private Subnet  |  |  |
|  |  +-----------------------+  |   |  | 10.0.1.0/24     | | 10.0.2.0/24     |  |  |
|  |  +-----------------------+  |   |  | (us-east-1a)    | | (us-east-1b)    |  |  |
|  |  | DynamoDB: tf-locks    |  |   |  +--------+--------+ +--------+--------+  |  |
|  |  | (State Locking)       |  |   |           |                   |           |  |
|  |  +-----------------------+  |   |  +--------v--------+ +--------v--------+  |  |
|  +-----------------------------+   |  | Route Table A   | | Route Table B   |  |  |
|                                    |  +--------+--------+ +--------+--------+  |  |
|  +-----------------------------+   |           |                   |           |  |
|  |     Gobernanza IAM Core     |   |           +---------+---------+           |  |
|  |                             |   |                     |                     |  |
|  |  * Execution Role           |   |           +---------v---------+           |  |
|  |    (Flink / Lambda)         |   |           | S3 Gateway        |           |  |
|  |    - S3 granular (prefix)   |   |           | Endpoint          |           |  |
|  |    - Kinesis + EFO + KMS    |   |           +---------+---------+           |  |
|  |                             |   |                     | (Tráfico privado)   |  |
|  |  * Control Plane Audit Role |   +---------------------|---------------------+  |
|  |    - ReadOnly metadatos     |                         v                        |
|  +-----------------------------+               [ Amazon S3 Service ]              |
|                                                                                   |
|  Servicios adicionales en stack: PostgreSQL 16 (:5432) | Apache Flink 1.20 (:8081)|
+-----------------------------------------------------------------------------------+
```

---

## Estructura del Proyecto

El código sigue el patrón de **composición por entornos** y **módulos reutilizables** agnósticos al ambiente:

```text
.
├── .env                        # (Local - ignorado por Git) Token LOCALSTACK_AUTH_TOKEN
├── .gitignore                  # Excluye .env, venv/, .terraform/, *.tfstate*, checkpoints/
├── README.md                   # Documentación técnica y guía de despliegue
├── PLAN_OUTPUT.md              # Evidencias de ejecución (plan, apply y VPC endpoint)
├── docker-compose.yml          # Orquestación local (LocalStack, PostgreSQL, Flink)
│
├── environments/
│   └── dev/                    # Punto de entrada y estado aislado para desarrollo
│       ├── backend.tf          # Configuración de state remoto en S3 + locking en DynamoDB
│       ├── provider.tf         # Provider AWS (~> 5.0), Terraform >= 1.5.0 y default_tags
│       ├── main.tf             # Instanciación de los módulos network e identity
│       ├── variables.tf        # Variables tipadas con bloques validation
│       ├── outputs.tf          # Salidas consolidadas para futuras etapas
│       ├── terraform.tfvars    # Parámetros concretos del entorno dev
│       └── .terraform.lock.hcl # Bloqueo de versiones de providers para consistencia en equipo
│
└── modules/                    # Bloques de infraestructura reutilizables
    ├── network/                # Capa de red privada aislada
    │   ├── main.tf
    │   ├── variables.tf
    │   └── outputs.tf
    │
    └── identity/               # Capa de seguridad y matriz IAM Core
        ├── main.tf
        ├── variables.tf
        └── outputs.tf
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

## Limpieza del Entorno

Para destruir la infraestructura gestionada por Terraform y detener los contenedores locales:

```bash
# 1. Eliminar los recursos de AWS en LocalStack (desde environments/dev)
cd environments/dev
tflocal destroy

# 2. Volver a la raíz y apagar los contenedores de Docker Compose
cd ../..
docker compose down
```
