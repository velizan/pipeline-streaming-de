# Identity: Módulo de gobernanza e IAM Core
# Rol de ejecución (Flink/Lambda) con mínimo privilegio y Rol de auditoría (ReadOnly)

data "aws_caller_identity" "current" {}

# ==============================================================================
# 1. ROL DE EJECUCIÓN PARA PROCESAMIENTO DE STREAMING (FLINK / LAMBDA)
# ==============================================================================

resource "aws_iam_role" "streaming_execution" {
  name        = "${var.environment}-streaming-execution-role"
  description = "Rol de ejecución de mínimo privilegio para servicios de procesamiento (Flink / Lambda)."

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowFlinkAndLambdaAssumeRole"
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          Service = [
            "kinesisanalytics.amazonaws.com",
            "lambda.amazonaws.com"
          ]
        }
      }
    ]
  })

  tags = {
    Name = "${var.environment}-streaming-execution-role"
  }
}

# Política 1: Acceso granular al Data Lake en S3 (Bucket y prefijo específico)
resource "aws_iam_policy" "s3_lakehouse_access" {
  name        = "${var.environment}-s3-lakehouse-granular-policy"
  description = "Permite listar el bucket y leer/escribir objetos únicamente bajo el prefijo autorizado."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowListBucketWithPrefixCondition"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.data_bucket_name}"
        Condition = {
          StringLike = {
            "s3:prefix" = ["${var.allowed_s3_prefix}*"]
          }
        }
      },
      {
        Sid    = "AllowReadWriteObjectsInAllowedPrefix"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject"
        ]
        Resource = "arn:aws:s3:::${var.data_bucket_name}/${var.allowed_s3_prefix}*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "attach_s3_access" {
  role       = aws_iam_role.streaming_execution.name
  policy_arn = aws_iam_policy.s3_lakehouse_access.arn
}

# Política 2: Perfilado de lectura avanzada de Kinesis para Apache Flink (Standard + Enhanced Fan-Out + KMS)
resource "aws_iam_policy" "flink_kinesis_consumer" {
  name        = "${var.environment}-flink-kinesis-consumer-policy"
  description = "Permisos mínimos de consumo de streams Kinesis (incluye Enhanced Fan-Out y descifrado KMS)."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowKinesisStreamRead"
        Effect = "Allow"
        Action = [
          "kinesis:GetRecords",
          "kinesis:GetShardIterator",
          "kinesis:DescribeStream",
          "kinesis:DescribeStreamSummary",
          "kinesis:ListShards"
        ]
        Resource = "arn:aws:kinesis:${var.region}:${data.aws_caller_identity.current.account_id}:stream/${var.kinesis_stream_name}"
      },
      {
        Sid    = "AllowKinesisEnhancedFanOut"
        Effect = "Allow"
        Action = [
          "kinesis:SubscribeToShard",
          "kinesis:DescribeStreamConsumer"
        ]
        Resource = "arn:aws:kinesis:${var.region}:${data.aws_caller_identity.current.account_id}:stream/${var.kinesis_stream_name}/consumer/*"
      },
      {
        Sid    = "AllowKmsDecryptViaKinesis"
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "arn:aws:kms:${var.region}:${data.aws_caller_identity.current.account_id}:key/${var.kinesis_kms_key_id}"
        Condition = {
          StringEquals = {
            "kms:ViaService" = "kinesis.${var.region}.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "attach_flink_kinesis" {
  role       = aws_iam_role.streaming_execution.name
  policy_arn = aws_iam_policy.flink_kinesis_consumer.arn
}

# ==============================================================================
# 2. ROL DE AUDITORÍA DE SOLO LECTURA (CONTROL PLANE)
# ==============================================================================

resource "aws_iam_role" "control_plane_audit" {
  name        = "${var.environment}-control-plane-audit-role"
  description = "Rol de solo lectura sobre metadatos del plano de control para auditoría y trazabilidad."

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowAccountIdentitiesAssumeAuditRole"
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
      }
    ]
  })

  tags = {
    Name = "${var.environment}-control-plane-audit-role"
  }
}

resource "aws_iam_policy" "control_plane_readonly" {
  name        = "${var.environment}-control-plane-audit-policy"
  description = "Inspección de solo lectura sobre IAM, VPC, S3 y Kinesis sin acceso a datos de negocio."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowIamMetadataRead"
        Effect = "Allow"
        Action = [
          "iam:Get*",
          "iam:List*"
        ]
        Resource = "*"
      },
      {
        Sid    = "AllowVpcNetworkDescribe"
        Effect = "Allow"
        Action = [
          "ec2:DescribeVpcs",
          "ec2:DescribeSubnets",
          "ec2:DescribeRouteTables",
          "ec2:DescribeVpcEndpoints"
        ]
        Resource = "*"
      },
      {
        Sid    = "AllowS3BucketMetadataRead"
        Effect = "Allow"
        Action = [
          "s3:ListAllMyBuckets",
          "s3:GetBucketLocation",
          "s3:GetBucketVersioning",
          "s3:GetBucketPolicy"
        ]
        Resource = "*"
      },
      {
        Sid    = "AllowKinesisStreamMetadataRead"
        Effect = "Allow"
        Action = [
          "kinesis:ListStreams",
          "kinesis:DescribeStreamSummary"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "attach_audit_readonly" {
  role       = aws_iam_role.control_plane_audit.name
  policy_arn = aws_iam_policy.control_plane_readonly.arn
}