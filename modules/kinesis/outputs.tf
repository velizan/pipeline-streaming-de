output "kinesis_stream_name" {
  description = "Nombre del Kinesis Data Stream creado."
  value       = aws_kinesis_stream.this.name
}

output "kinesis_stream_arn" {
  description = "ARN del Kinesis Data Stream creado."
  value       = aws_kinesis_stream.this.arn
}

output "firehose_delivery_stream_name" {
  description = "Nombre del delivery stream de Kinesis Data Firehose."
  value       = aws_kinesis_firehose_delivery_stream.this.name
}

output "firehose_delivery_stream_arn" {
  description = "ARN del delivery stream de Kinesis Data Firehose."
  value       = aws_kinesis_firehose_delivery_stream.this.arn
}

output "firehose_role_arn" {
  description = "ARN del rol IAM asignado a Kinesis Data Firehose."
  value       = aws_iam_role.firehose.arn
}

output "kms_key_id" {
  description = "ID de la clave KMS generada para cifrar el stream de Kinesis."
  value       = aws_kms_key.kinesis.key_id
}