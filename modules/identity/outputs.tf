# Outputs: execution_role_arn, audit_role_arn

output "execution_role_arn" {
  description = "ARN del rol IAM de ejecución para servicios de procesamiento (Flink / Lambda)."
  value       = aws_iam_role.streaming_execution.arn
}

output "audit_role_arn" {
  description = "ARN del rol IAM de solo lectura del plano de control para auditoría."
  value       = aws_iam_role.control_plane_audit.arn
}

output "flink_kinesis_policy_arn" {
  description = "ARN de la política gestionada perfilada para consumo avanzado de Kinesis por Flink."
  value       = aws_iam_policy.flink_kinesis_consumer.arn
}