# Invocación de los módulos network e identity

module "network" {
  source = "../../modules/network"

  environment          = var.environment
  region               = var.region
  vpc_cidr             = var.vpc_cidr
  private_subnet_cidrs = var.private_subnet_cidrs
  availability_zones   = var.availability_zones
}

module "identity" {
  source = "../../modules/identity"

  environment         = var.environment
  region              = var.region
  data_bucket_name    = var.data_bucket_name
  allowed_s3_prefix   = var.allowed_s3_prefix
  kinesis_stream_name = var.kinesis_stream_name
  kinesis_kms_key_id  = var.kinesis_kms_key_id
}

