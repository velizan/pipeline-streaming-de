variable "environment" {
  description = "Nombre del entorno utilizado para nombrar los roles y políticas IAM."
  type        = string
}

variable "region" {
  description = "Región de AWS utilizada para construir los ARNs de Kinesis y KMS."
  type        = string
}

variable "data_bucket_name" {
  description = "Nombre del bucket S3 objetivo sobre el cual se aplicarán permisos granulares."
  type        = string
}

variable "allowed_s3_prefix" {
  description = "Ruta o prefijo exacto dentro del bucket donde el rol de ejecución puede leer y escribir objetos."
  type        = string

  validation {
    condition     = !startswith(var.allowed_s3_prefix, "/")
    error_message = "El prefijo de S3 no debe comenzar con barra inclinada (/)."
  }
}

variable "kinesis_stream_name" {
  description = "Nombre del stream de Kinesis Data Streams que consumirá Apache Flink en futuras etapas."
  type        = string

  validation {
    condition     = length(trimspace(var.kinesis_stream_name)) > 0
    error_message = "El nombre del stream de Kinesis no puede estar vacío."
  }
}

variable "kinesis_kms_key_id" {
  description = "ID o ARN de la clave KMS (CMK) utilizada para cifrar los registros del stream de Kinesis."
  type        = string

  validation {
    condition     = length(trimspace(var.kinesis_kms_key_id)) > 0
    error_message = "El identificador de la clave KMS no puede estar vacío."
  }
}