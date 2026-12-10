variable "environment" {
  description = "Nombre del entorno (dev, staging, prod) para etiquetado y nombrado de recursos."
  type        = string
}

variable "stream_name" {
  description = "Nombre dinámico del Kinesis Data Stream."
  type        = string

  validation {
    condition     = length(trimspace(var.stream_name)) > 0
    error_message = "El nombre del stream de Kinesis no puede estar vacío."
  }
}

variable "shard_count" {
  description = "Cantidad de shards provisionados (1 shard = 1 MB/s de escritura). Para 2 MB/s se requieren al menos 2 shards."
  type        = number
  default     = 2

  validation {
    condition     = var.shard_count >= 2
    error_message = "El stream debe contar con al menos 2 shards en modo PROVISIONED."
  }
}

variable "retention_period" {
  description = "Período de retención de registros en horas (mínimo 24, máximo 8760)."
  type        = number
  default     = 24

  validation {
    condition     = var.retention_period >= 24 && var.retention_period <= 8760
    error_message = "La retención debe estar entre 24 y 8760 horas."
  }
}

variable "destination_bucket_arn" {
  description = "ARN del bucket S3 destino donde Firehose persistirá los datos crudos."
  type        = string
}

variable "s3_prefix" {
  description = "Prefijo dinámico en S3 para la entrega de Firehose (ej: ingesta/year=!{timestamp:yyyy}/)."
  type        = string
  default     = "ingesta/year=!{timestamp:yyyy}/month=!{timestamp:MM}/day=!{timestamp:dd}/"
}

variable "s3_error_prefix" {
  description = "Prefijo dinámico en S3 para registros fallidos de Firehose."
  type        = string
  default     = "errors/!{firehose:error-output-type}/year=!{timestamp:yyyy}/"
}

variable "buffering_size" {
  description = "Tamaño de buffer en MB antes de escribir en S3 (1 a 128 MB)."
  type        = number
  default     = 5
}

variable "buffering_interval" {
  description = "Intervalo máximo de buffer en segundos antes de escribir en S3 (60 a 900 s)."
  type        = number
  default     = 60
}