# Módulo de red aislada
# Outputs: vpc_id, private_subnet_ids,

output "vpc_id" {
  description = "ID de la VPC principal de datos."
  value       = aws_vpc.data_vpc.id
}

output "private_subnet_ids" {
  description = "Lista de IDs de las subredes privadas creadas."
  value       = aws_subnet.private[*].id
}

output "private_route_table_ids" {
  description = "Lista de IDs de las tablas de rutas privadas asociadas al S3 Gateway Endpoint."
  value       = aws_route_table.private[*].id
}

output "s3_endpoint_id" {
  description = "ID del VPC Gateway Endpoint para S3."
  value       = aws_vpc_endpoint.s3.id
}