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