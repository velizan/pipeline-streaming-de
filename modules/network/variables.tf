# Inputs: cidr_block, environment, availability_zones, etc.

variable "environment" {
  description = "Nombre del entorno utilizado para etiquetar y nombrar recursos de red."
  type        = string
}

variable "region" {
  description = "Región de AWS utilizada para construir el service_name del S3 Gateway Endpoint."
  type        = string
}

variable "vpc_cidr" {
  description = "Bloque CIDR IPv4 de la VPC."
  type        = string

  validation {
    condition     = can(cidrnetmask(var.vpc_cidr))
    error_message = "El vpc_cidr pasado al módulo network no es válido."
  }
}

variable "private_subnet_cidrs" {
  description = "Lista de bloques CIDR para las subredes privadas."
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_cidrs) >= 2
    error_message = "El módulo network requiere al menos 2 subredes privadas."
  }
}

variable "availability_zones" {
  description = "Zonas de disponibilidad donde se distribuirán las subredes privadas."
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) == length(var.private_subnet_cidrs)
    error_message = "La cantidad de availability_zones debe coincidir con private_subnet_cidrs."
  }
}