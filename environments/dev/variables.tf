# Variables tipadas del entorno (env, region, vpc_cidr, etc.)

variable "environment" {
  description = "Nombre del entorno de despliegue (ej. dev, staging, prod)."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "El entorno debe ser 'dev', 'staging' o 'prod'."
  }
}

variable "region" {
  description = "Región de AWS donde se desplegará la infraestructura."
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]{1}$", var.region))
    error_message = "La región debe tener un formato AWS válido (ej. us-east-1)."
  }
}

variable "vpc_cidr" {
  description = "Bloque CIDR IPv4 principal para la VPC de datos."
  type        = string

  validation {
    condition     = can(cidrnetmask(var.vpc_cidr))
    error_message = "El bloque vpc_cidr debe ser una dirección CIDR IPv4 válida (ej. 10.0.0.0/16)."
  }
}

variable "private_subnet_cidrs" {
  description = "Lista de bloques CIDR para las subredes privadas aisladas (mínimo 2)."
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_cidrs) >= 2 && alltrue([for cidr in var.private_subnet_cidrs : can(cidrnetmask(cidr))])
    error_message = "Debes especificar al menos 2 bloques CIDR IPv4 válidos para las subredes privadas."
  }
}

variable "availability_zones" {
  description = "Lista de zonas de disponibilidad correspondientes a las subredes privadas."
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) >= 2
    error_message = "Debes especificar al menos 2 zonas de disponibilidad distintas."
  }
}

variable "data_bucket_name" {
  description = "Nombre del bucket S3 del Data Lake al que accederán los roles IAM."
  type        = string

  validation {
    condition     = length(var.data_bucket_name) >= 3 && length(var.data_bucket_name) <= 63
    error_message = "El nombre del bucket S3 debe tener entre 3 y 63 caracteres."
  }
}

variable "allowed_s3_prefix" {
  description = "Prefijo específico dentro del bucket S3 permitido para escritura/lectura de procesamiento."
  type        = string

  validation {
    condition     = length(trimspace(var.allowed_s3_prefix)) > 0
    error_message = "El prefijo permitido de S3 no puede estar vacío."
  }
}


variable "kinesis_stream_name" {
  description = "Nombre del stream de Kinesis Data Streams proyectado para la ingesta en tiempo real."
  type        = string

  validation {
    condition     = length(trimspace(var.kinesis_stream_name)) > 0
    error_message = "El nombre del stream de Kinesis no puede estar vacío."
  }
}

variable "kinesis_kms_key_id" {
  description = "ID de la clave KMS (CMK) proyectada para cifrar el stream de Kinesis."
  type        = string

  validation {
    condition     = length(trimspace(var.kinesis_kms_key_id)) > 0
    error_message = "El ID de la clave KMS no puede estar vacío."
  }
}