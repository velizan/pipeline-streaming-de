# Invocación de los módulos network, identity y kinesis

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

module "kinesis" {
  source = "../../modules/kinesis"

  environment            = var.environment
  stream_name            = var.kinesis_stream_name
  shard_count            = 2
  retention_period       = 24
  destination_bucket_arn = aws_s3_bucket.lakehouse.arn
  s3_prefix              = "ingesta/year=!{timestamp:yyyy}/month=!{timestamp:MM}/day=!{timestamp:dd}/"
  buffering_size         = 5
  buffering_interval     = 60
}

# Creación del bucket lakehouse-streaming-dev en environments/dev/

resource "aws_s3_bucket" "lakehouse" {
  bucket = var.data_bucket_name

  tags = {
    Name  = var.data_bucket_name
    Layer = "Bronze"
  }
}

resource "aws_s3_bucket_versioning" "lakehouse" {
  bucket = aws_s3_bucket.lakehouse.id

  versioning_configuration {
    status = "Enabled"
  }
}

