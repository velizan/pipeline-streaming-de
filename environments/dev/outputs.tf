output "vpc_id" {
  description = "ID de la VPC desplegada en el entorno dev."
  value       = module.network.vpc_id
}

output "private_subnet_ids" {
  description = "IDs de las subredes privadas desplegadas en dev."
  value       = module.network.private_subnet_ids
}

output "s3_endpoint_id" {
  description = "ID del S3 Gateway Endpoint creado en dev."
  value       = module.network.s3_endpoint_id
}

output "execution_role_arn" {
  description = "ARN del rol IAM de ejecución para Flink y Lambda en dev."
  value       = module.identity.execution_role_arn
}

output "audit_role_arn" {
  description = "ARN del rol IAM de solo lectura del plano de control en dev."
  value       = module.identity.audit_role_arn
}

# Salidas del modulo kinesis

output "lakehouse_bucket_name" {
  description = "Nombre del bucket S3 destino del Data Lake."
  value       = aws_s3_bucket.lakehouse.bucket
}

output "kinesis_stream_name" {
  description = "Nombre del Kinesis Data Stream en dev."
  value       = module.kinesis.kinesis_stream_name
}

output "kinesis_stream_arn" {
  description = "ARN del Kinesis Data Stream en dev."
  value       = module.kinesis.kinesis_stream_arn
}

output "firehose_delivery_stream_name" {
  description = "Nombre del delivery stream de Firehose en dev."
  value       = module.kinesis.firehose_delivery_stream_name
}