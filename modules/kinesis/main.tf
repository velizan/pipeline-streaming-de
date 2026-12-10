data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# 1. Cifrado KMS para Kinesis Data Stream
resource "aws_kms_key" "kinesis" {
  description             = "Clave CMK para cifrado en reposo de ${var.stream_name}"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name        = "${var.environment}-kinesis-kms-key"
    Environment = var.environment
  }
}

resource "aws_kms_alias" "kinesis" {
  name          = "alias/${var.environment}-kinesis-stream"
  target_key_id = aws_kms_key.kinesis.key_id
}

# 2. Kinesis Data Stream (Modo PROVISIONED, 2 shards = 2 MB/s)
resource "aws_kinesis_stream" "this" {
  name             = var.stream_name
  shard_count      = var.shard_count
  retention_period = var.retention_period

  stream_mode_details {
    stream_mode = "PROVISIONED"
  }

  encryption_type = "KMS"
  kms_key_id      = aws_kms_key.kinesis.key_id

  shard_level_metrics = [
    "IncomingBytes",
    "IncomingRecords",
    "OutgoingBytes",
    "OutgoingRecords",
    "WriteProvisionedThroughputExceeded",
    "ReadProvisionedThroughputExceeded",
    "IteratorAgeMilliseconds",
  ]

  tags = {
    Name        = var.stream_name
    Environment = var.environment
    Layer       = "Ingestion"
  }
}

# 3. CloudWatch Logs para auditoría de entregas de Firehose
resource "aws_cloudwatch_log_group" "firehose" {
  name              = "/aws/kinesisfirehose/${var.environment}-${var.stream_name}"
  retention_in_days = 7

  tags = {
    Name        = "${var.environment}-firehose-log-group"
    Environment = var.environment
  }
}

resource "aws_cloudwatch_log_stream" "firehose" {
  name           = "S3Delivery"
  log_group_name = aws_cloudwatch_log_group.firehose.name
}

# 4. IAM Role y Políticas de Mínimo Privilegio para Firehose
resource "aws_iam_role" "firehose" {
  name = "${var.environment}-firehose-delivery-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowFirehoseAssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "firehose.amazonaws.com"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })

  tags = {
    Name        = "${var.environment}-firehose-delivery-role"
    Environment = var.environment
  }
}

resource "aws_iam_policy" "firehose_permissions" {
  name        = "${var.environment}-firehose-delivery-policy"
  description = "Permite a Firehose leer del stream de Kinesis, descifrar con KMS, escribir en S3 y enviar logs a CloudWatch."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowKinesisSourceRead"
        Effect = "Allow"
        Action = [
          "kinesis:DescribeStream",
          "kinesis:DescribeStreamSummary",
          "kinesis:GetShardIterator",
          "kinesis:GetRecords",
          "kinesis:ListShards",
          "kinesis:SubscribeToShard"
        ]
        Resource = aws_kinesis_stream.this.arn
      },
      {
        Sid    = "AllowKmsDecryptStream"
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = aws_kms_key.kinesis.arn
        Condition = {
          StringEquals = {
            "kms:ViaService" = "kinesis.${data.aws_region.current.name}.amazonaws.com"
          }
        }
      },
      {
        Sid    = "AllowS3LakehouseWrite"
        Effect = "Allow"
        Action = [
          "s3:AbortMultipartUpload",
          "s3:GetBucketLocation",
          "s3:GetObject",
          "s3:ListBucket",
          "s3:ListBucketMultipartUploads",
          "s3:PutObject"
        ]
        Resource = [
          var.destination_bucket_arn,
          "${var.destination_bucket_arn}/*"
        ]
      },
      {
        Sid    = "AllowCloudWatchLogsWrite"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${aws_cloudwatch_log_group.firehose.arn}:*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "firehose" {
  role       = aws_iam_role.firehose.name
  policy_arn = aws_iam_policy.firehose_permissions.arn
}

# 5. Kinesis Data Firehose Delivery Stream -> S3 (Bronze Layer)
resource "aws_kinesis_firehose_delivery_stream" "this" {
  name        = "${var.environment}-${var.stream_name}-firehose"
  destination = "extended_s3"

  kinesis_source_configuration {
    kinesis_stream_arn = aws_kinesis_stream.this.arn
    role_arn           = aws_iam_role.firehose.arn
  }

  extended_s3_configuration {
    role_arn            = aws_iam_role.firehose.arn
    bucket_arn          = var.destination_bucket_arn
    prefix              = var.s3_prefix
    error_output_prefix = var.s3_error_prefix
    buffering_size      = var.buffering_size
    buffering_interval  = var.buffering_interval
    compression_format  = "UNCOMPRESSED"

    cloudwatch_logging_options {
      enabled         = true
      log_group_name  = aws_cloudwatch_log_group.firehose.name
      log_stream_name = aws_cloudwatch_log_stream.firehose.name
    }
  }

  tags = {
    Name        = "${var.environment}-${var.stream_name}-firehose"
    Environment = var.environment
    Layer       = "Bronze"
  }

  depends_on = [aws_iam_role_policy_attachment.firehose]
}

# 6. Observabilidad: Alarmas CloudWatch para Throttling
resource "aws_cloudwatch_metric_alarm" "write_throughput_exceeded" {
  alarm_name          = "${var.environment}-${var.stream_name}-write-throttling"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "WriteProvisionedThroughputExceeded"
  namespace           = "AWS/Kinesis"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  alarm_description   = "Alerta cuando se excede la capacidad de escritura provisionada (1 MB/s o 1000 rec/s por shard)."
  treat_missing_data  = "notBreaching"

  dimensions = {
    StreamName = aws_kinesis_stream.this.name
  }

  tags = {
    Environment = var.environment
  }
}

resource "aws_cloudwatch_metric_alarm" "read_throughput_exceeded" {
  alarm_name          = "${var.environment}-${var.stream_name}-read-throttling"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "ReadProvisionedThroughputExceeded"
  namespace           = "AWS/Kinesis"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  alarm_description   = "Alerta cuando se excede la capacidad de lectura provisionada (2 MB/s por shard)."
  treat_missing_data  = "notBreaching"

  dimensions = {
    StreamName = aws_kinesis_stream.this.name
  }

  tags = {
    Environment = var.environment
  }
}