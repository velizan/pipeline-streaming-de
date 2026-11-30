# Evidencias de Despliegue — Pre-entrega 1 (Infraestructura Base e IAM Core)

* **Entorno:** `dev` (`us-east-1`)
* **Herramientas:** Terraform (`tflocal`) + LocalStack (`http://localhost:4566`)
* **Backend remoto:** S3 (`tf-state-dev`) + DynamoDB (`tf-locks`)

---

## 1. Salida de `tflocal plan`

Validación previa del grafo de dependencias y cálculo de recursos a crear:

```text
============================================================================
  WARNING: 'tflocal' is deprecated. Use 'lstk terraform' instead.
============================================================================

  'tflocal' no longer receives updates.

  Get started with 'lstk', the new LocalStack CLI:
  [https://docs.localstack.cloud/aws/developer-tools/running-localstack/lstk/](https://docs.localstack.cloud/aws/developer-tools/running-localstack/lstk/)

  Switch your scripts and CI workflows to 'lstk terraform':
  [https://docs.localstack.cloud/aws/developer-tools/running-localstack/lstk/migration/#infrastructure-as-code](https://docs.localstack.cloud/aws/developer-tools/running-localstack/lstk/migration/#infrastructure-as-code)

============================================================================

Continuing with 'tflocal'...

╷
│ Warning: Deprecated Parameter
│ 
│ The parameter "dynamodb_table" is deprecated. Use parameter "use_lockfile" instead.
╵
module.identity.data.aws_caller_identity.current: Reading...
module.identity.data.aws_caller_identity.current: Read complete after 0s [id=000000000000]

Terraform used the selected providers to generate the following execution plan. Resource actions are
indicated with the following symbols:
  + create

Terraform will perform the following actions:

  # module.identity.aws_iam_policy.control_plane_readonly will be created
  + resource "aws_iam_policy" "control_plane_readonly" {
      + arn              = (known after apply)
      + attachment_count = (known after apply)
      + description      = "Inspección de solo lectura sobre IAM, VPC, S3 y Kinesis sin acceso a datos de negocio."
      + id               = (known after apply)
      + name             = "dev-control-plane-audit-policy"
      + name_prefix      = (known after apply)
      + path             = "/"
      + policy           = jsonencode(
            {
              + Statement = [
                  + {
                      + Action   = [
                          + "iam:Get*",
                          + "iam:List*",
                        ]
                      + Effect   = "Allow"
                      + Resource = "*"
                      + Sid      = "AllowIamMetadataRead"
                    },
                  + {
                      + Action   = [
                          + "ec2:DescribeVpcs",
                          + "ec2:DescribeSubnets",
                          + "ec2:DescribeRouteTables",
                          + "ec2:DescribeVpcEndpoints",
                        ]
                      + Effect   = "Allow"
                      + Resource = "*"
                      + Sid      = "AllowVpcNetworkDescribe"
                    },
                  + {
                      + Action   = [
                          + "s3:ListAllMyBuckets",
                          + "s3:GetBucketLocation",
                          + "s3:GetBucketVersioning",
                          + "s3:GetBucketPolicy",
                        ]
                      + Effect   = "Allow"
                      + Resource = "*"
                      + Sid      = "AllowS3BucketMetadataRead"
                    },
                  + {
                      + Action   = [
                          + "kinesis:ListStreams",
                          + "kinesis:DescribeStreamSummary",
                        ]
                      + Effect   = "Allow"
                      + Resource = "*"
                      + Sid      = "AllowKinesisStreamMetadataRead"
                    },
                ]
              + Version   = "2012-10-17"
            }
        )
      + policy_id        = (known after apply)
      + tags_all         = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
        }
    }

  # module.identity.aws_iam_policy.flink_kinesis_consumer will be created
  + resource "aws_iam_policy" "flink_kinesis_consumer" {
      + arn              = (known after apply)
      + attachment_count = (known after apply)
      + description      = "Permisos mínimos de consumo de streams Kinesis (incluye Enhanced Fan-Out y descifrado KMS)."
      + id               = (known after apply)
      + name             = "dev-flink-kinesis-consumer-policy"
      + name_prefix      = (known after apply)
      + path             = "/"
      + policy           = jsonencode(
            {
              + Statement = [
                  + {
                      + Action   = [
                          + "kinesis:GetRecords",
                          + "kinesis:GetShardIterator",
                          + "kinesis:DescribeStream",
                          + "kinesis:DescribeStreamSummary",
                          + "kinesis:ListShards",
                        ]
                      + Effect   = "Allow"
                      + Resource = "arn:aws:kinesis:us-east-1:000000000000:stream/telemetry-events-dev"
                      + Sid      = "AllowKinesisStreamRead"
                    },
                  + {
                      + Action   = [
                          + "kinesis:SubscribeToShard",
                          + "kinesis:DescribeStreamConsumer",
                        ]
                      + Effect   = "Allow"
                      + Resource = "arn:aws:kinesis:us-east-1:000000000000:stream/telemetry-events-dev/consumer/*"
                      + Sid      = "AllowKinesisEnhancedFanOut"
                    },
                  + {
                      + Action    = [
                          + "kms:Decrypt",
                          + "kms:GenerateDataKey",
                        ]
                      + Condition = {
                          + StringEquals = {
                              + "kms:ViaService" = "kinesis.us-east-1.amazonaws.com"
                            }
                        }
                      + Effect    = "Allow"
                      + Resource  = "arn:aws:kms:us-east-1:000000000000:key/1234abcd-12ab-34cd-56ef-1234567890ab"
                      + Sid       = "AllowKmsDecryptViaKinesis"
                    },
                ]
              + Version   = "2012-10-17"
            }
        )
      + policy_id        = (known after apply)
      + tags_all         = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
        }
    }

  # module.identity.aws_iam_policy.s3_lakehouse_access will be created
  + resource "aws_iam_policy" "s3_lakehouse_access" {
      + arn              = (known after apply)
      + attachment_count = (known after apply)
      + description      = "Permite listar el bucket y leer/escribir objetos únicamente bajo el prefijo autorizado."
      + id               = (known after apply)
      + name             = "dev-s3-lakehouse-granular-policy"
      + name_prefix      = (known after apply)
      + path             = "/"
      + policy           = jsonencode(
            {
              + Statement = [
                  + {
                      + Action    = [
                          + "s3:ListBucket",
                        ]
                      + Condition = {
                          + StringLike = {
                              + "s3:prefix" = [
                                  + "raw/events/*",
                                ]
                            }
                        }
                      + Effect    = "Allow"
                      + Resource  = "arn:aws:s3:::lakehouse-streaming-dev"
                      + Sid       = "AllowListBucketWithPrefixCondition"
                    },
                  + {
                      + Action   = [
                          + "s3:GetObject",
                          + "s3:PutObject",
                        ]
                      + Effect   = "Allow"
                      + Resource = "arn:aws:s3:::lakehouse-streaming-dev/raw/events/*"
                      + Sid      = "AllowReadWriteObjectsInAllowedPrefix"
                    },
                ]
              + Version   = "2012-10-17"
            }
        )
      + policy_id        = (known after apply)
      + tags_all         = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
        }
    }

  # module.identity.aws_iam_role.control_plane_audit will be created
  + resource "aws_iam_role" "control_plane_audit" {
      + arn                   = (known after apply)
      + assume_role_policy    = jsonencode(
            {
              + Statement = [
                  + {
                      + Action    = "sts:AssumeRole"
                      + Effect    = "Allow"
                      + Principal = {
                          + AWS = "arn:aws:iam::000000000000:root"
                        }
                      + Sid       = "AllowAccountIdentitiesAssumeAuditRole"
                    },
                ]
              + Version   = "2012-10-17"
            }
        )
      + create_date           = (known after apply)
      + description           = "Rol de solo lectura sobre metadatos del plano de control para auditoría y trazabilidad."
      + force_detach_policies = false
      + id                    = (known after apply)
      + managed_policy_arns   = (known after apply)
      + max_session_duration  = 3600
      + name                  = "dev-control-plane-audit-role"
      + name_prefix           = (known after apply)
      + path                  = "/"
      + tags                  = {
          + "Name" = "dev-control-plane-audit-role"
        }
      + tags_all              = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-control-plane-audit-role"
        }
      + unique_id             = (known after apply)

      + inline_policy (known after apply)
    }

  # module.identity.aws_iam_role.streaming_execution will be created
  + resource "aws_iam_role" "streaming_execution" {
      + arn                   = (known after apply)
      + assume_role_policy    = jsonencode(
            {
              + Statement = [
                  + {
                      + Action    = "sts:AssumeRole"
                      + Effect    = "Allow"
                      + Principal = {
                          + Service = [
                              + "kinesisanalytics.amazonaws.com",
                              + "lambda.amazonaws.com",
                            ]
                        }
                      + Sid       = "AllowFlinkAndLambdaAssumeRole"
                    },
                ]
              + Version   = "2012-10-17"
            }
        )
      + create_date           = (known after apply)
      + description           = "Rol de ejecución de mínimo privilegio para servicios de procesamiento (Flink / Lambda)."
      + force_detach_policies = false
      + id                    = (known after apply)
      + managed_policy_arns   = (known after apply)
      + max_session_duration  = 3600
      + name                  = "dev-streaming-execution-role"
      + name_prefix           = (known after apply)
      + path                  = "/"
      + tags                  = {
          + "Name" = "dev-streaming-execution-role"
        }
      + tags_all              = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-streaming-execution-role"
        }
      + unique_id             = (known after apply)

      + inline_policy (known after apply)
    }

  # module.identity.aws_iam_role_policy_attachment.attach_audit_readonly will be created
  + resource "aws_iam_role_policy_attachment" "attach_audit_readonly" {
      + id         = (known after apply)
      + policy_arn = (known after apply)
      + role       = "dev-control-plane-audit-role"
    }

  # module.identity.aws_iam_role_policy_attachment.attach_flink_kinesis will be created
  + resource "aws_iam_role_policy_attachment" "attach_flink_kinesis" {
      + id         = (known after apply)
      + policy_arn = (known after apply)
      + role       = "dev-streaming-execution-role"
    }

  # module.identity.aws_iam_role_policy_attachment.attach_s3_access will be created
  + resource "aws_iam_role_policy_attachment" "attach_s3_access" {
      + id         = (known after apply)
      + policy_arn = (known after apply)
      + role       = "dev-streaming-execution-role"
    }

  # module.network.aws_route_table.private[0] will be created
  + resource "aws_route_table" "private" {
      + arn              = (known after apply)
      + id               = (known after apply)
      + owner_id         = (known after apply)
      + propagating_vgws = (known after apply)
      + route            = (known after apply)
      + tags             = {
          + "Name" = "dev-private-rt-us-east-1a"
        }
      + tags_all         = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-private-rt-us-east-1a"
        }
      + vpc_id           = (known after apply)
    }

  # module.network.aws_route_table.private[1] will be created
  + resource "aws_route_table" "private" {
      + arn              = (known after apply)
      + id               = (known after apply)
      + owner_id         = (known after apply)
      + propagating_vgws = (known after apply)
      + route            = (known after apply)
      + tags             = {
          + "Name" = "dev-private-rt-us-east-1b"
        }
      + tags_all         = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-private-rt-us-east-1b"
        }
      + vpc_id           = (known after apply)
    }

  # module.network.aws_route_table_association.private[0] will be created
  + resource "aws_route_table_association" "private" {
      + id             = (known after apply)
      + route_table_id = (known after apply)
      + subnet_id      = (known after apply)
    }

  # module.network.aws_route_table_association.private[1] will be created
  + resource "aws_route_table_association" "private" {
      + id             = (known after apply)
      + route_table_id = (known after apply)
      + subnet_id      = (known after apply)
    }

  # module.network.aws_subnet.private[0] will be created
  + resource "aws_subnet" "private" {
      + arn                                            = (known after apply)
      + assign_ipv6_address_on_creation                = false
      + availability_zone                              = "us-east-1a"
      + availability_zone_id                           = (known after apply)
      + cidr_block                                     = "10.0.1.0/24"
      + enable_dns64                                   = false
      + enable_resource_name_dns_a_record_on_launch    = false
      + enable_resource_name_dns_aaaa_record_on_launch = false
      + id                                             = (known after apply)
      + ipv6_cidr_block_association_id                 = (known after apply)
      + ipv6_native                                    = false
      + map_public_ip_on_launch                        = false
      + owner_id                                       = (known after apply)
      + private_dns_hostname_type_on_launch            = (known after apply)
      + tags                                           = {
          + "Name" = "dev-private-us-east-1a"
          + "Tier" = "Private"
        }
      + tags_all                                       = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-private-us-east-1a"
          + "Tier"        = "Private"
        }
      + vpc_id                                         = (known after apply)
    }

  # module.network.aws_subnet.private[1] will be created
  + resource "aws_subnet" "private" {
      + arn                                            = (known after apply)
      + assign_ipv6_address_on_creation                = false
      + availability_zone                              = "us-east-1b"
      + availability_zone_id                           = (known after apply)
      + cidr_block                                     = "10.0.2.0/24"
      + enable_dns64                                   = false
      + enable_resource_name_dns_a_record_on_launch    = false
      + enable_resource_name_dns_aaaa_record_on_launch = false
      + id                                             = (known after apply)
      + ipv6_cidr_block_association_id                 = (known after apply)
      + ipv6_native                                    = false
      + map_public_ip_on_launch                        = false
      + owner_id                                       = (known after apply)
      + private_dns_hostname_type_on_launch            = (known after apply)
      + tags                                           = {
          + "Name" = "dev-private-us-east-1b"
          + "Tier" = "Private"
        }
      + tags_all                                       = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-private-us-east-1b"
          + "Tier"        = "Private"
        }
      + vpc_id                                         = (known after apply)
    }

  # module.network.aws_vpc.data_vpc will be created
  + resource "aws_vpc" "data_vpc" {
      + arn                                  = (known after apply)
      + cidr_block                           = "10.0.0.0/16"
      + default_network_acl_id               = (known after apply)
      + default_route_table_id               = (known after apply)
      + default_security_group_id            = (known after apply)
      + dhcp_options_id                      = (known after apply)
      + enable_dns_hostnames                 = true
      + enable_dns_support                   = true
      + enable_network_address_usage_metrics = (known after apply)
      + id                                   = (known after apply)
      + instance_tenancy                     = "default"
      + ipv6_association_id                  = (known after apply)
      + ipv6_cidr_block                      = (known after apply)
      + ipv6_cidr_block_network_border_group = (known after apply)
      + main_route_table_id                  = (known after apply)
      + owner_id                             = (known after apply)
      + tags                                 = {
          + "Name" = "dev-data-vpc"
        }
      + tags_all                             = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-data-vpc"
        }
    }

  # module.network.aws_vpc_endpoint.s3 will be created
  + resource "aws_vpc_endpoint" "s3" {
      + arn                   = (known after apply)
      + cidr_blocks           = (known after apply)
      + dns_entry             = (known after apply)
      + id                    = (known after apply)
      + ip_address_type       = (known after apply)
      + network_interface_ids = (known after apply)
      + owner_id              = (known after apply)
      + policy                = (known after apply)
      + prefix_list_id        = (known after apply)
      + private_dns_enabled   = (known after apply)
      + requester_managed     = (known after apply)
      + route_table_ids       = (known after apply)
      + security_group_ids    = (known after apply)
      + service_name          = "com.amazonaws.us-east-1.s3"
      + service_region        = (known after apply)
      + state                 = (known after apply)
      + subnet_ids            = (known after apply)
      + tags                  = {
          + "Name" = "dev-s3-gateway-endpoint"
        }
      + tags_all              = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-s3-gateway-endpoint"
        }
      + vpc_endpoint_type     = "Gateway"
      + vpc_id                = (known after apply)

      + dns_options (known after apply)

      + subnet_configuration (known after apply)
    }

Plan: 16 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + audit_role_arn     = (known after apply)
  + execution_role_arn = (known after apply)
  + private_subnet_ids = [
      + (known after apply),
      + (known after apply),
    ]
  + s3_endpoint_id     = (known after apply)
  + vpc_id             = (known after apply)

─────────────────────────────────────────────────────────────────────────────────────────────────────────

Note: You didn't use the -out option to save this plan, so Terraform can't guarantee to take exactly
these actions if you run "terraform apply" now.
``` 

## 2. Salida de `tfapply`

Ejecución del despliegue en LocalStack y exportación de los outputs de red e identidad:

```text
============================================================================
  WARNING: 'tflocal' is deprecated. Use 'lstk terraform' instead.
============================================================================

  'tflocal' no longer receives updates.

  Get started with 'lstk', the new LocalStack CLI:
  [https://docs.localstack.cloud/aws/developer-tools/running-localstack/lstk/](https://docs.localstack.cloud/aws/developer-tools/running-localstack/lstk/)

  Switch your scripts and CI workflows to 'lstk terraform':
  [https://docs.localstack.cloud/aws/developer-tools/running-localstack/lstk/migration/#infrastructure-as-code](https://docs.localstack.cloud/aws/developer-tools/running-localstack/lstk/migration/#infrastructure-as-code)

============================================================================

Continuing with 'tflocal'...

╷
│ Warning: Deprecated Parameter
│ 
│ The parameter "dynamodb_table" is deprecated. Use parameter "use_lockfile" instead.
╵
module.identity.data.aws_caller_identity.current: Reading...
module.identity.data.aws_caller_identity.current: Read complete after 0s [id=000000000000]

Terraform used the selected providers to generate the following execution plan. Resource actions are
indicated with the following symbols:
  + create

Terraform will perform the following actions:

  # module.identity.aws_iam_policy.control_plane_readonly will be created
  + resource "aws_iam_policy" "control_plane_readonly" {
      + arn              = (known after apply)
      + attachment_count = (known after apply)
      + description      = "Inspección de solo lectura sobre IAM, VPC, S3 y Kinesis sin acceso a datos de negocio."
      + id               = (known after apply)
      + name             = "dev-control-plane-audit-policy"
      + name_prefix      = (known after apply)
      + path             = "/"
      + policy           = jsonencode(
            {
              + Statement = [
                  + {
                      + Action   = [
                          + "iam:Get*",
                          + "iam:List*",
                        ]
                      + Effect   = "Allow"
                      + Resource = "*"
                      + Sid      = "AllowIamMetadataRead"
                    },
                  + {
                      + Action   = [
                          + "ec2:DescribeVpcs",
                          + "ec2:DescribeSubnets",
                          + "ec2:DescribeRouteTables",
                          + "ec2:DescribeVpcEndpoints",
                        ]
                      + Effect   = "Allow"
                      + Resource = "*"
                      + Sid      = "AllowVpcNetworkDescribe"
                    },
                  + {
                      + Action   = [
                          + "s3:ListAllMyBuckets",
                          + "s3:GetBucketLocation",
                          + "s3:GetBucketVersioning",
                          + "s3:GetBucketPolicy",
                        ]
                      + Effect   = "Allow"
                      + Resource = "*"
                      + Sid      = "AllowS3BucketMetadataRead"
                    },
                  + {
                      + Action   = [
                          + "kinesis:ListStreams",
                          + "kinesis:DescribeStreamSummary",
                        ]
                      + Effect   = "Allow"
                      + Resource = "*"
                      + Sid      = "AllowKinesisStreamMetadataRead"
                    },
                ]
              + Version   = "2012-10-17"
            }
        )
      + policy_id        = (known after apply)
      + tags_all         = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
        }
    }

  # module.identity.aws_iam_policy.flink_kinesis_consumer will be created
  + resource "aws_iam_policy" "flink_kinesis_consumer" {
      + arn              = (known after apply)
      + attachment_count = (known after apply)
      + description      = "Permisos mínimos de consumo de streams Kinesis (incluye Enhanced Fan-Out y descifrado KMS)."
      + id               = (known after apply)
      + name             = "dev-flink-kinesis-consumer-policy"
      + name_prefix      = (known after apply)
      + path             = "/"
      + policy           = jsonencode(
            {
              + Statement = [
                  + {
                      + Action   = [
                          + "kinesis:GetRecords",
                          + "kinesis:GetShardIterator",
                          + "kinesis:DescribeStream",
                          + "kinesis:DescribeStreamSummary",
                          + "kinesis:ListShards",
                        ]
                      + Effect   = "Allow"
                      + Resource = "arn:aws:kinesis:us-east-1:000000000000:stream/telemetry-events-dev"
                      + Sid      = "AllowKinesisStreamRead"
                    },
                  + {
                      + Action   = [
                          + "kinesis:SubscribeToShard",
                          + "kinesis:DescribeStreamConsumer",
                        ]
                      + Effect   = "Allow"
                      + Resource = "arn:aws:kinesis:us-east-1:000000000000:stream/telemetry-events-dev/consumer/*"
                      + Sid      = "AllowKinesisEnhancedFanOut"
                    },
                  + {
                      + Action    = [
                          + "kms:Decrypt",
                          + "kms:GenerateDataKey",
                        ]
                      + Condition = {
                          + StringEquals = {
                              + "kms:ViaService" = "kinesis.us-east-1.amazonaws.com"
                            }
                        }
                      + Effect    = "Allow"
                      + Resource  = "arn:aws:kms:us-east-1:000000000000:key/1234abcd-12ab-34cd-56ef-1234567890ab"
                      + Sid       = "AllowKmsDecryptViaKinesis"
                    },
                ]
              + Version   = "2012-10-17"
            }
        )
      + policy_id        = (known after apply)
      + tags_all         = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
        }
    }

  # module.identity.aws_iam_policy.s3_lakehouse_access will be created
  + resource "aws_iam_policy" "s3_lakehouse_access" {
      + arn              = (known after apply)
      + attachment_count = (known after apply)
      + description      = "Permite listar el bucket y leer/escribir objetos únicamente bajo el prefijo autorizado."
      + id               = (known after apply)
      + name             = "dev-s3-lakehouse-granular-policy"
      + name_prefix      = (known after apply)
      + path             = "/"
      + policy           = jsonencode(
            {
              + Statement = [
                  + {
                      + Action    = [
                          + "s3:ListBucket",
                        ]
                      + Condition = {
                          + StringLike = {
                              + "s3:prefix" = [
                                  + "raw/events/*",
                                ]
                            }
                        }
                      + Effect    = "Allow"
                      + Resource  = "arn:aws:s3:::lakehouse-streaming-dev"
                      + Sid       = "AllowListBucketWithPrefixCondition"
                    },
                  + {
                      + Action   = [
                          + "s3:GetObject",
                          + "s3:PutObject",
                        ]
                      + Effect   = "Allow"
                      + Resource = "arn:aws:s3:::lakehouse-streaming-dev/raw/events/*"
                      + Sid      = "AllowReadWriteObjectsInAllowedPrefix"
                    },
                ]
              + Version   = "2012-10-17"
            }
        )
      + policy_id        = (known after apply)
      + tags_all         = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
        }
    }

  # module.identity.aws_iam_role.control_plane_audit will be created
  + resource "aws_iam_role" "control_plane_audit" {
      + arn                   = (known after apply)
      + assume_role_policy    = jsonencode(
            {
              + Statement = [
                  + {
                      + Action    = "sts:AssumeRole"
                      + Effect    = "Allow"
                      + Principal = {
                          + AWS = "arn:aws:iam::000000000000:root"
                        }
                      + Sid       = "AllowAccountIdentitiesAssumeAuditRole"
                    },
                ]
              + Version   = "2012-10-17"
            }
        )
      + create_date           = (known after apply)
      + description           = "Rol de solo lectura sobre metadatos del plano de control para auditoría y trazabilidad."
      + force_detach_policies = false
      + id                    = (known after apply)
      + managed_policy_arns   = (known after apply)
      + max_session_duration  = 3600
      + name                  = "dev-control-plane-audit-role"
      + name_prefix           = (known after apply)
      + path                  = "/"
      + tags                  = {
          + "Name" = "dev-control-plane-audit-role"
        }
      + tags_all              = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-control-plane-audit-role"
        }
      + unique_id             = (known after apply)

      + inline_policy (known after apply)
    }

  # module.identity.aws_iam_role.streaming_execution will be created
  + resource "aws_iam_role" "streaming_execution" {
      + arn                   = (known after apply)
      + assume_role_policy    = jsonencode(
            {
              + Statement = [
                  + {
                      + Action    = "sts:AssumeRole"
                      + Effect    = "Allow"
                      + Principal = {
                          + Service = [
                              + "kinesisanalytics.amazonaws.com",
                              + "lambda.amazonaws.com",
                            ]
                        }
                      + Sid       = "AllowFlinkAndLambdaAssumeRole"
                    },
                ]
              + Version   = "2012-10-17"
            }
        )
      + create_date           = (known after apply)
      + description           = "Rol de ejecución de mínimo privilegio para servicios de procesamiento (Flink / Lambda)."
      + force_detach_policies = false
      + id                    = (known after apply)
      + managed_policy_arns   = (known after apply)
      + max_session_duration  = 3600
      + name                  = "dev-streaming-execution-role"
      + name_prefix           = (known after apply)
      + path                  = "/"
      + tags                  = {
          + "Name" = "dev-streaming-execution-role"
        }
      + tags_all              = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-streaming-execution-role"
        }
      + unique_id             = (known after apply)

      + inline_policy (known after apply)
    }

  # module.identity.aws_iam_role_policy_attachment.attach_audit_readonly will be created
  + resource "aws_iam_role_policy_attachment" "attach_audit_readonly" {
      + id         = (known after apply)
      + policy_arn = (known after apply)
      + role       = "dev-control-plane-audit-role"
    }

  # module.identity.aws_iam_role_policy_attachment.attach_flink_kinesis will be created
  + resource "aws_iam_role_policy_attachment" "attach_flink_kinesis" {
      + id         = (known after apply)
      + policy_arn = (known after apply)
      + role       = "dev-streaming-execution-role"
    }

  # module.identity.aws_iam_role_policy_attachment.attach_s3_access will be created
  + resource "aws_iam_role_policy_attachment" "attach_s3_access" {
      + id         = (known after apply)
      + policy_arn = (known after apply)
      + role       = "dev-streaming-execution-role"
    }

  # module.network.aws_route_table.private[0] will be created
  + resource "aws_route_table" "private" {
      + arn              = (known after apply)
      + id               = (known after apply)
      + owner_id         = (known after apply)
      + propagating_vgws = (known after apply)
      + route            = (known after apply)
      + tags             = {
          + "Name" = "dev-private-rt-us-east-1a"
        }
      + tags_all         = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-private-rt-us-east-1a"
        }
      + vpc_id           = (known after apply)
    }

  # module.network.aws_route_table.private[1] will be created
  + resource "aws_route_table" "private" {
      + arn              = (known after apply)
      + id               = (known after apply)
      + owner_id         = (known after apply)
      + propagating_vgws = (known after apply)
      + route            = (known after apply)
      + tags             = {
          + "Name" = "dev-private-rt-us-east-1b"
        }
      + tags_all         = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-private-rt-us-east-1b"
        }
      + vpc_id           = (known after apply)
    }

  # module.network.aws_route_table_association.private[0] will be created
  + resource "aws_route_table_association" "private" {
      + id             = (known after apply)
      + route_table_id = (known after apply)
      + subnet_id      = (known after apply)
    }

  # module.network.aws_route_table_association.private[1] will be created
  + resource "aws_route_table_association" "private" {
      + id             = (known after apply)
      + route_table_id = (known after apply)
      + subnet_id      = (known after apply)
    }

  # module.network.aws_subnet.private[0] will be created
  + resource "aws_subnet" "private" {
      + arn                                            = (known after apply)
      + assign_ipv6_address_on_creation                = false
      + availability_zone                              = "us-east-1a"
      + availability_zone_id                           = (known after apply)
      + cidr_block                                     = "10.0.1.0/24"
      + enable_dns64                                   = false
      + enable_resource_name_dns_a_record_on_launch    = false
      + enable_resource_name_dns_aaaa_record_on_launch = false
      + id                                             = (known after apply)
      + ipv6_cidr_block_association_id                 = (known after apply)
      + ipv6_native                                    = false
      + map_public_ip_on_launch                        = false
      + owner_id                                       = (known after apply)
      + private_dns_hostname_type_on_launch            = (known after apply)
      + tags                                           = {
          + "Name" = "dev-private-us-east-1a"
          + "Tier" = "Private"
        }
      + tags_all                                       = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-private-us-east-1a"
          + "Tier"        = "Private"
        }
      + vpc_id                                         = (known after apply)
    }

  # module.network.aws_subnet.private[1] will be created
  + resource "aws_subnet" "private" {
      + arn                                            = (known after apply)
      + assign_ipv6_address_on_creation                = false
      + availability_zone                              = "us-east-1b"
      + availability_zone_id                           = (known after apply)
      + cidr_block                                     = "10.0.2.0/24"
      + enable_dns64                                   = false
      + enable_resource_name_dns_a_record_on_launch    = false
      + enable_resource_name_dns_aaaa_record_on_launch = false
      + id                                             = (known after apply)
      + ipv6_cidr_block_association_id                 = (known after apply)
      + ipv6_native                                    = false
      + map_public_ip_on_launch                        = false
      + owner_id                                       = (known after apply)
      + private_dns_hostname_type_on_launch            = (known after apply)
      + tags                                           = {
          + "Name" = "dev-private-us-east-1b"
          + "Tier" = "Private"
        }
      + tags_all                                       = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-private-us-east-1b"
          + "Tier"        = "Private"
        }
      + vpc_id                                         = (known after apply)
    }

  # module.network.aws_vpc.data_vpc will be created
  + resource "aws_vpc" "data_vpc" {
      + arn                                  = (known after apply)
      + cidr_block                           = "10.0.0.0/16"
      + default_network_acl_id               = (known after apply)
      + default_route_table_id               = (known after apply)
      + default_security_group_id            = (known after apply)
      + dhcp_options_id                      = (known after apply)
      + enable_dns_hostnames                 = true
      + enable_dns_support                   = true
      + enable_network_address_usage_metrics = (known after apply)
      + id                                   = (known after apply)
      + instance_tenancy                     = "default"
      + ipv6_association_id                  = (known after apply)
      + ipv6_cidr_block                      = (known after apply)
      + ipv6_cidr_block_network_border_group = (known after apply)
      + main_route_table_id                  = (known after apply)
      + owner_id                             = (known after apply)
      + tags                                 = {
          + "Name" = "dev-data-vpc"
        }
      + tags_all                             = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-data-vpc"
        }
    }

  # module.network.aws_vpc_endpoint.s3 will be created
  + resource "aws_vpc_endpoint" "s3" {
      + arn                   = (known after apply)
      + cidr_blocks           = (known after apply)
      + dns_entry             = (known after apply)
      + id                    = (known after apply)
      + ip_address_type       = (known after apply)
      + network_interface_ids = (known after apply)
      + owner_id              = (known after apply)
      + policy                = (known after apply)
      + prefix_list_id        = (known after apply)
      + private_dns_enabled   = (known after apply)
      + requester_managed     = (known after apply)
      + route_table_ids       = (known after apply)
      + security_group_ids    = (known after apply)
      + service_name          = "com.amazonaws.us-east-1.s3"
      + service_region        = (known after apply)
      + state                 = (known after apply)
      + subnet_ids            = (known after apply)
      + tags                  = {
          + "Name" = "dev-s3-gateway-endpoint"
        }
      + tags_all              = {
          + "Environment" = "dev"
          + "ManagedBy"   = "terraform"
          + "Name"        = "dev-s3-gateway-endpoint"
        }
      + vpc_endpoint_type     = "Gateway"
      + vpc_id                = (known after apply)

      + dns_options (known after apply)

      + subnet_configuration (known after apply)
    }

Plan: 16 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + audit_role_arn     = (known after apply)
  + execution_role_arn = (known after apply)
  + private_subnet_ids = [
      + (known after apply),
      + (known after apply),
    ]
  + s3_endpoint_id     = (known after apply)
  + vpc_id             = (known after apply)

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes

module.identity.aws_iam_policy.s3_lakehouse_access: Creating...
module.identity.aws_iam_policy.flink_kinesis_consumer: Creating...
module.identity.aws_iam_role.control_plane_audit: Creating...
module.identity.aws_iam_role.streaming_execution: Creating...
module.network.aws_vpc.data_vpc: Creating...
module.identity.aws_iam_policy.control_plane_readonly: Creating...
module.identity.aws_iam_policy.s3_lakehouse_access: Creation complete after 0s [id=arn:aws:iam::000000000000:policy/dev-s3-lakehouse-granular-policy]
module.identity.aws_iam_policy.control_plane_readonly: Creation complete after 0s [id=arn:aws:iam::000000000000:policy/dev-control-plane-audit-policy]
module.identity.aws_iam_policy.flink_kinesis_consumer: Creation complete after 0s [id=arn:aws:iam::000000000000:policy/dev-flink-kinesis-consumer-policy]
module.identity.aws_iam_role.streaming_execution: Creation complete after 0s [id=dev-streaming-execution-role]
module.identity.aws_iam_role_policy_attachment.attach_s3_access: Creating...
module.identity.aws_iam_role_policy_attachment.attach_flink_kinesis: Creating...
module.identity.aws_iam_role.control_plane_audit: Creation complete after 0s [id=dev-control-plane-audit-role]
module.identity.aws_iam_role_policy_attachment.attach_audit_readonly: Creating...
module.identity.aws_iam_role_policy_attachment.attach_s3_access: Creation complete after 0s [id=dev-streaming-execution-role-20261127031627488100000002]
module.identity.aws_iam_role_policy_attachment.attach_flink_kinesis: Creation complete after 1s [id=dev-streaming-execution-role-20261127031627487800000001]
module.identity.aws_iam_role_policy_attachment.attach_audit_readonly: Creation complete after 1s [id=dev-control-plane-audit-role-20261127031627500700000003]
module.network.aws_vpc.data_vpc: Still creating... [00m10s elapsed]
module.network.aws_vpc.data_vpc: Creation complete after 11s [id=vpc-c44dac2a51ce6d1eb]
module.network.aws_route_table.private[1]: Creating...
module.network.aws_route_table.private[0]: Creating...
module.network.aws_subnet.private[0]: Creating...
module.network.aws_subnet.private[1]: Creating...
module.network.aws_subnet.private[0]: Creation complete after 0s [id=subnet-07fca4862b0bb72bc]
module.network.aws_subnet.private[1]: Creation complete after 0s [id=subnet-3a1fa72dcefd4980f]
module.network.aws_route_table.private[1]: Creation complete after 0s [id=rtb-4a9787207c87f2bdd]
module.network.aws_route_table.private[0]: Creation complete after 0s [id=rtb-c98a841a760537583]
module.network.aws_route_table_association.private[1]: Creating...
module.network.aws_route_table_association.private[0]: Creating...
module.network.aws_vpc_endpoint.s3: Creating...
module.network.aws_route_table_association.private[0]: Creation complete after 2s [id=rtbassoc-c29cefb5ce3d07bd4]
module.network.aws_route_table_association.private[1]: Creation complete after 2s [id=rtbassoc-2c9a1b93fe461a332]
module.network.aws_vpc_endpoint.s3: Creation complete after 7s [id=vpce-b419d45d2bb49bdf9]

Apply complete! Resources: 16 added, 0 changed, 0 destroyed.

Outputs:

audit_role_arn = "arn:aws:iam::000000000000:role/dev-control-plane-audit-role"
execution_role_arn = "arn:aws:iam::000000000000:role/dev-streaming-execution-role"
private_subnet_ids = [
  "subnet-07fca4862b0bb72bc",
  "subnet-3a1fa72dcefd4980f",
]
s3_endpoint_id = "vpce-b419d45d2bb49bdf9"
vpc_id = "vpc-c44dac2a51ce6d1eb"
 ```

 ## 3. Verificación del S3 Gateway Endpoint (`ec2 describe-vpc-endpoints`)

 Comprobación mediante AWS CLI de que el endpoint de tipo Gateway para `com.amazonaws.us-east-1.s3` se encuentra en estado `available` y asociado a las tablas de rutas privadas:

 ```bash
 aws --endpoint-url=http://localhost:4566 ec2 describe-vpc-endpoints --no-cli-pager
 ```

 ```json
 {
    "VpcEndpoints": [
        {
            "VpcEndpointId": "vpce-b419d45d2bb49bdf9",
            "VpcEndpointType": "Gateway",
            "VpcId": "vpc-c44dac2a51ce6d1eb",
            "ServiceName": "com.amazonaws.us-east-1.s3",
            "State": "available",
            "PolicyDocument": "{\"Statement\": [{\"Effect\": \"Allow\", \"Principal\": \"*\", \"Action\": \"*\", \"Resource\": \"*\"}]}",
            "RouteTableIds": [
                "rtb-c98a841a760537583",
                "rtb-4a9787207c87f2bdd"
            ],
            "SubnetIds": [],
            "Groups": [],
            "IpAddressType": "ipv4",
            "DnsOptions": {
                "DnsRecordIpType": "ipv4"
            },
            "PrivateDnsEnabled": false,
            "RequesterManaged": false,
            "NetworkInterfaceIds": [],
            "DnsEntries": [],
            "CreationTimestamp": "2026-11-27T03:16:38+00:00",
            "Tags": [
                {
                    "Key": "Environment",
                    "Value": "dev"
                },
                {
                    "Key": "ManagedBy",
                    "Value": "terraform"
                },
                {
                    "Key": "Name",
                    "Value": "dev-s3-gateway-endpoint"
                }
            ],
            "OwnerId": "000000000000"
        }
    ]
}
 ```