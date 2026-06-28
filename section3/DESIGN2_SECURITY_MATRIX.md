# Design 2: Security Matrix

## Comprehensive Security Controls

This document provides a detailed security matrix covering all aspects of the image processing architecture.

---

## Table of Contents

1. [IAM Roles & Policies](#iam-roles--policies)
2. [Encryption Controls](#encryption-controls)
3. [Network Security](#network-security)
4. [Access Control Matrix](#access-control-matrix)
5. [Compliance Mapping](#compliance-mapping)
6. [Security Monitoring](#security-monitoring)

---

## IAM Roles & Policies

### 1. Lambda Upload Handler Role

**Role Name**: `lambda-upload-handler-role`

**Permissions**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowS3Upload",
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:PutObjectAcl"
      ],
      "Resource": "arn:aws:s3:::images-raw/*",
      "Condition": {
        "StringEquals": {
          "s3:x-amz-server-side-encryption": "aws:kms"
        }
      }
    },
    {
      "Sid": "AllowDynamoDBWrite",
      "Effect": "Allow",
      "Action": [
        "dynamodb:PutItem"
      ],
      "Resource": "arn:aws:dynamodb:us-east-1:ACCOUNT_ID:table/ImageMetadata"
    },
    {
      "Sid": "AllowKMSEncrypt",
      "Effect": "Allow",
      "Action": [
        "kms:Encrypt",
        "kms:GenerateDataKey"
      ],
      "Resource": "arn:aws:kms:us-east-1:ACCOUNT_ID:key/image-kms-key-id"
    },
    {
      "Sid": "AllowCloudWatchLogs",
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "arn:aws:logs:us-east-1:ACCOUNT_ID:log-group:/aws/lambda/lambda-upload-handler:*"
    }
  ]
}
```

**Trust Policy**:
```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {"Service": "lambda.amazonaws.com"},
    "Action": "sts:AssumeRole"
  }]
}
```

---

### 2. Lambda Kafka Consumer Role

**Role Name**: `lambda-kafka-consumer-role`

**Permissions**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowMSKAccess",
      "Effect": "Allow",
      "Action": [
        "kafka:DescribeCluster",
        "kafka:GetBootstrapBrokers"
      ],
      "Resource": "arn:aws:kafka:us-east-1:ACCOUNT_ID:cluster/image-kafka-cluster/*"
    },
    {
      "Sid": "AllowVPCForLambda",
      "Effect": "Allow",
      "Action": [
        "ec2:CreateNetworkInterface",
        "ec2:DescribeNetworkInterfaces",
        "ec2:DeleteNetworkInterface"
      ],
      "Resource": "*"
    },
    {
      "Sid": "AllowSecretsManagerRead",
      "Effect": "Allow",
      "Action": [
        "secretsmanager:GetSecretValue"
      ],
      "Resource": "arn:aws:secretsmanager:us-east-1:ACCOUNT_ID:secret:msk-kafka-credentials-*"
    },
    {
      "Sid": "AllowS3Upload",
      "Effect": "Allow",
      "Action": ["s3:PutObject"],
      "Resource": "arn:aws:s3:::images-raw/*"
    },
    {
      "Sid": "AllowDynamoDBWrite",
      "Effect": "Allow",
      "Action": ["dynamodb:PutItem"],
      "Resource": "arn:aws:dynamodb:us-east-1:ACCOUNT_ID:table/ImageMetadata"
    },
    {
      "Sid": "AllowKMSEncrypt",
      "Effect": "Allow",
      "Action": ["kms:Encrypt", "kms:GenerateDataKey"],
      "Resource": "arn:aws:kms:us-east-1:ACCOUNT_ID:key/image-kms-key-id"
    },
    {
      "Sid": "AllowCloudWatchLogs",
      "Effect": "Allow",
      "Action": ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"],
      "Resource": "arn:aws:logs:us-east-1:ACCOUNT_ID:log-group:/aws/lambda/lambda-kafka-consumer:*"
    }
  ]
}
```

---

### 3. Lambda Image Processor Role

**Role Name**: `lambda-image-processor-role`

**Permissions**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowS3ReadRaw",
      "Effect": "Allow",
      "Action": ["s3:GetObject"],
      "Resource": "arn:aws:s3:::images-raw/*"
    },
    {
      "Sid": "AllowS3WriteProcessed",
      "Effect": "Allow",
      "Action": ["s3:PutObject"],
      "Resource": "arn:aws:s3:::images-processed/*",
      "Condition": {
        "StringEquals": {
          "s3:x-amz-server-side-encryption": "aws:kms"
        }
      }
    },
    {
      "Sid": "AllowDynamoDBUpdate",
      "Effect": "Allow",
      "Action": ["dynamodb:UpdateItem"],
      "Resource": "arn:aws:dynamodb:us-east-1:ACCOUNT_ID:table/ImageMetadata"
    },
    {
      "Sid": "AllowSQS",
      "Effect": "Allow",
      "Action": [
        "sqs:ReceiveMessage",
        "sqs:DeleteMessage",
        "sqs:GetQueueAttributes",
        "sqs:SendMessage"
      ],
      "Resource": [
        "arn:aws:sqs:us-east-1:ACCOUNT_ID:image-processing-queue",
        "arn:aws:sqs:us-east-1:ACCOUNT_ID:image-processing-dlq"
      ]
    },
    {
      "Sid": "AllowKMS",
      "Effect": "Allow",
      "Action": ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey"],
      "Resource": "arn:aws:kms:us-east-1:ACCOUNT_ID:key/image-kms-key-id"
    },
    {
      "Sid": "AllowCloudWatchLogs",
      "Effect": "Allow",
      "Action": ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"],
      "Resource": "arn:aws:logs:us-east-1:ACCOUNT_ID:log-group:/aws/lambda/lambda-image-processor:*"
    },
    {
      "Sid": "AllowXRayTracing",
      "Effect": "Allow",
      "Action": ["xray:PutTraceSegments", "xray:PutTelemetryRecords"],
      "Resource": "*"
    }
  ]
}
```

---

### 4. QuickSight Analyst Role

**Role Name**: `quicksight-analyst-role`

**Permissions**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowAthenaQuery",
      "Effect": "Allow",
      "Action": [
        "athena:StartQueryExecution",
        "athena:GetQueryExecution",
        "athena:GetQueryResults",
        "athena:StopQueryExecution",
        "athena:ListWorkGroups"
      ],
      "Resource": "arn:aws:athena:us-east-1:ACCOUNT_ID:workgroup/analysts-workgroup"
    },
    {
      "Sid": "AllowGlueCatalogRead",
      "Effect": "Allow",
      "Action": [
        "glue:GetDatabase",
        "glue:GetTable",
        "glue:GetPartitions"
      ],
      "Resource": [
        "arn:aws:glue:us-east-1:ACCOUNT_ID:catalog",
        "arn:aws:glue:us-east-1:ACCOUNT_ID:database/image_analytics",
        "arn:aws:glue:us-east-1:ACCOUNT_ID:table/image_analytics/*"
      ]
    },
    {
      "Sid": "AllowS3ReadQueryResults",
      "Effect": "Allow",
      "Action": ["s3:GetObject", "s3:ListBucket"],
      "Resource": [
        "arn:aws:s3:::athena-query-results",
        "arn:aws:s3:::athena-query-results/*"
      ]
    },
    {
      "Sid": "AllowS3ReadDataLake",
      "Effect": "Allow",
      "Action": ["s3:GetObject", "s3:ListBucket"],
      "Resource": [
        "arn:aws:s3:::images-processed",
        "arn:aws:s3:::images-processed/*"
      ]
    }
  ]
}
```

---

### 5. Engineer MSK Admin Role

**Role Name**: `engineer-msk-admin-role`

**Permissions**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowMSKManagement",
      "Effect": "Allow",
      "Action": [
        "kafka:DescribeCluster",
        "kafka:GetBootstrapBrokers",
        "kafka:UpdateBrokerStorage",
        "kafka:ListClusters",
        "kafka:ListNodes"
      ],
      "Resource": "arn:aws:kafka:us-east-1:ACCOUNT_ID:cluster/image-kafka-cluster/*"
    },
    {
      "Sid": "AllowCloudWatchMetrics",
      "Effect": "Allow",
      "Action": [
        "cloudwatch:GetMetricStatistics",
        "cloudwatch:ListMetrics"
      ],
      "Resource": "*"
    },
    {
      "Sid": "DenyS3Access",
      "Effect": "Deny",
      "Action": "s3:*",
      "Resource": "*"
    },
    {
      "Sid": "DenyDynamoDBAccess",
      "Effect": "Deny",
      "Action": "dynamodb:*",
      "Resource": "*"
    }
  ]
}
```

---

## Encryption Controls

### Encryption at Rest

| Resource | Encryption Method | Key Management | Rotation |
|----------|-------------------|----------------|----------|
| **S3 Buckets** (`images-raw`, `images-processed`) | SSE-KMS | Customer-managed key | Annual (automatic) |
| **DynamoDB** (`ImageMetadata`) | KMS at rest | Customer-managed key | Annual (automatic) |
| **Amazon MSK** | EBS volume encryption | AWS-managed key | Annual (automatic) |
| **CloudWatch Logs** | KMS encryption | Customer-managed key | Annual (automatic) |
| **Athena Query Results** | SSE-S3 | AWS-managed key | N/A |
| **SQS Messages** | KMS encryption | Customer-managed key | Annual (automatic) |

### Encryption in Transit

| Connection | Protocol | Certificate | Minimum TLS Version |
|------------|----------|-------------|---------------------|
| **User → API Gateway** | HTTPS | AWS ACM (auto-renewed) | TLS 1.2 |
| **API Gateway → Lambda** | HTTPS | AWS-managed | TLS 1.2 |
| **Kafka Producer → MSK** | TLS | Self-signed or ACM | TLS 1.2 |
| **Lambda → S3** | HTTPS | AWS-managed | TLS 1.2 |
| **Lambda → DynamoDB** | HTTPS | AWS-managed | TLS 1.2 |
| **Lambda → SQS** | HTTPS | AWS-managed | TLS 1.2 |
| **Athena → S3** | HTTPS | AWS-managed | TLS 1.2 |
| **QuickSight → Athena** | HTTPS | AWS-managed | TLS 1.2 |

### KMS Key Policy

```json
{
  "Id": "image-kms-key-policy",
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Enable IAM policies",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::ACCOUNT_ID:root"
      },
      "Action": "kms:*",
      "Resource": "*"
    },
    {
      "Sid": "Allow services to use key",
      "Effect": "Allow",
      "Principal": {
        "Service": [
          "s3.amazonaws.com",
          "dynamodb.amazonaws.com",
          "logs.amazonaws.com",
          "sqs.amazonaws.com"
        ]
      },
      "Action": [
        "kms:Decrypt",
        "kms:Encrypt",
        "kms:GenerateDataKey"
      ],
      "Resource": "*",
      "Condition": {
        "StringEquals": {
          "kms:ViaService": [
            "s3.us-east-1.amazonaws.com",
            "dynamodb.us-east-1.amazonaws.com"
          ]
        }
      }
    },
    {
      "Sid": "Allow Lambda roles to use key",
      "Effect": "Allow",
      "Principal": {
        "AWS": [
          "arn:aws:iam::ACCOUNT_ID:role/lambda-upload-handler-role",
          "arn:aws:iam::ACCOUNT_ID:role/lambda-image-processor-role",
          "arn:aws:iam::ACCOUNT_ID:role/lambda-kafka-consumer-role"
        ]
      },
      "Action": [
        "kms:Decrypt",
        "kms:Encrypt",
        "kms:GenerateDataKey"
      ],
      "Resource": "*"
    },
    {
      "Sid": "Allow CloudTrail to encrypt logs",
      "Effect": "Allow",
      "Principal": {
        "Service": "cloudtrail.amazonaws.com"
      },
      "Action": [
        "kms:GenerateDataKey",
        "kms:Decrypt"
      ],
      "Resource": "*",
      "Condition": {
        "StringLike": {
          "kms:EncryptionContext:aws:cloudtrail:arn": "arn:aws:cloudtrail:*:ACCOUNT_ID:trail/*"
        }
      }
    }
  ]
}
```

---

## Network Security

### VPC Architecture

```
VPC: 10.0.0.0/16

PUBLIC SUBNETS (IGW attached):
- 10.0.1.0/24 (us-east-1a) → NAT Gateway A
- 10.0.2.0/24 (us-east-1b) → NAT Gateway B

PRIVATE SUBNETS (No IGW):
- 10.0.10.0/24 (us-east-1a) → MSK Broker 1, Lambda ENIs
- 10.0.11.0/24 (us-east-1b) → MSK Broker 2, Lambda ENIs

ROUTE TABLES:
- Public RT: 0.0.0.0/0 → IGW
- Private RT: 0.0.0.0/0 → NAT Gateway (for outbound only)
```

### Security Groups

#### 1. MSK Security Group

**Name**: `sg-msk-cluster`

**Inbound Rules**:
| Type | Protocol | Port | Source | Description |
|------|----------|------|--------|-------------|
| Custom TCP | TCP | 9092 | sg-lambda-processor | Kafka TLS from Lambda |
| Custom TCP | TCP | 2181 | sg-lambda-processor | ZooKeeper (if needed) |

**Outbound Rules**:
| Type | Protocol | Port | Destination | Description |
|------|----------|------|-------------|-------------|
| All traffic | All | All | 0.0.0.0/0 | Allow all outbound |

#### 2. Lambda Security Group

**Name**: `sg-lambda-processor`

**Inbound Rules**:
| Type | Protocol | Port | Source | Description |
|------|----------|------|--------|-------------|
| None | - | - | - | Lambda functions don't accept inbound |

**Outbound Rules**:
| Type | Protocol | Port | Destination | Description |
|------|----------|------|-------------|-------------|
| HTTPS | TCP | 443 | pl-xxxxxx (S3 prefix list) | S3 VPC Endpoint |
| HTTPS | TCP | 443 | pl-yyyyyy (DynamoDB prefix list) | DynamoDB VPC Endpoint |
| Custom TCP | TCP | 9092 | sg-msk-cluster | Kafka TLS to MSK |
| HTTPS | TCP | 443 | 0.0.0.0/0 | Secrets Manager, CloudWatch |

#### 3. VPC Endpoint Security Group

**Name**: `sg-vpc-endpoints`

**Inbound Rules**:
| Type | Protocol | Port | Source | Description |
|------|----------|------|--------|-------------|
| HTTPS | TCP | 443 | sg-lambda-processor | Lambda to VPC endpoints |

**Outbound Rules**:
| Type | Protocol | Port | Destination | Description |
|------|----------|------|-------------|-------------|
| All traffic | All | All | 0.0.0.0/0 | Allow all outbound |

### VPC Endpoints (Private Connectivity)

| Endpoint Type | Service | Purpose |
|---------------|---------|---------|
| **Gateway** | S3 | Lambda → S3 (no internet) |
| **Gateway** | DynamoDB | Lambda → DynamoDB (no internet) |
| **Interface** | Secrets Manager | Lambda → Secrets (no internet) |
| **Interface** | CloudWatch Logs | Lambda → CloudWatch (no internet) |
| **Interface** | SQS | Lambda → SQS (no internet) |

**Cost**: $0.01/hour per endpoint = ~$7/month per interface endpoint

---

## Access Control Matrix

### Human Users

| Role | S3 Raw | S3 Processed | DynamoDB | MSK | Lambda | Athena | QuickSight |
|------|--------|--------------|----------|-----|--------|--------|------------|
| **Admin** | Full | Full | Full | Full | Full | Full | Full |
| **Engineer** | List | List | Read | Full | Deploy | Read | - |
| **Analyst** | - | Read | - | - | - | Full | Full |
| **Developer** | Write (test bucket) | - | Write (dev table) | - | Deploy (dev) | Read | - |

### Service Roles

| Service | S3 Raw | S3 Processed | DynamoDB | MSK | SQS | KMS |
|---------|--------|--------------|----------|-----|-----|-----|
| **API Gateway** | - | - | - | - | - | - |
| **Lambda Upload** | Write | - | Write | - | - | Encrypt |
| **Lambda Kafka** | Write | - | Write | Read | - | Encrypt |
| **Lambda Processor** | Read | Write | Update | - | Read/Write | Encrypt/Decrypt |
| **Glue Crawler** | Read | Read | Read | - | - | Decrypt |
| **Athena** | - | Read | Read | - | - | Decrypt |

### API Gateway Authentication

**Option 1: API Key**
- Simple for small deployments
- API Gateway generates keys
- Rotate every 90 days

**Option 2: AWS Cognito**
- OAuth 2.0 / OpenID Connect
- User pools for authentication
- JWT tokens for authorization

**Option 3: IAM Authorization**
- Use SigV4 signing
- Best for service-to-service

**Recommended**: API Key for MVP, migrate to Cognito for production

---

## Compliance Mapping

### GDPR Compliance

| Requirement | Implementation | Evidence |
|-------------|----------------|----------|
| **Art. 17: Right to Erasure** | 7-day auto-deletion (S3 Lifecycle + DynamoDB TTL) | CloudWatch logs show deletions |
| **Art. 25: Data Protection by Design** | Encryption at rest/transit, least privilege | KMS keys, IAM policies |
| **Art. 32: Security of Processing** | KMS encryption, TLS 1.2+, VPC isolation | Config rules, CloudTrail |
| **Art. 33: Breach Notification** | CloudTrail + GuardDuty alerts within 72 hours | SNS notifications |
| **Art. 35: Data Protection Impact Assessment (DPIA)** | This security document | This document |

### SOC 2 Type II Compliance

| Control | Implementation | Audit Evidence |
|---------|----------------|----------------|
| **CC6.1: Logical Access** | IAM roles, MFA, SSO | IAM policy review, MFA status |
| **CC6.6: Encryption** | KMS at rest, TLS in transit | Config rule: "s3-bucket-ssl-requests-only" |
| **CC7.2: System Monitoring** | CloudWatch, CloudTrail, X-Ray | CloudWatch dashboards, CloudTrail logs |
| **CC8.1: Change Management** | Terraform IaC, GitHub PR approvals | Git commit history, PR reviews |

### HIPAA Compliance (If Applicable)

| Requirement | Implementation | Evidence |
|-------------|----------------|----------|
| **164.312(a)(1): Access Control** | IAM roles, MFA | IAM policy review |
| **164.312(c)(1): Integrity** | S3 versioning, CloudTrail | S3 bucket config, CloudTrail logs |
| **164.312(d): Person/Entity Authentication** | MFA, IAM | IAM MFA status report |
| **164.312(e)(1): Encryption** | KMS at rest, TLS in transit | Config rules |

**Note**: AWS has BAA (Business Associate Agreement) available for HIPAA compliance.

---

## Security Monitoring

### CloudWatch Alarms

| Alarm | Metric | Threshold | Action |
|-------|--------|-----------|--------|
| **Unauthorized API Calls** | CloudTrail: UnauthorizedOperation | > 5 in 5 min | SNS → Security team |
| **Failed Lambda Invocations** | Lambda: Errors | > 1% in 5 min | SNS → DevOps |
| **S3 Bucket Policy Changed** | CloudTrail: PutBucketPolicy | Any event | SNS → Security team |
| **KMS Key Deletion Scheduled** | CloudTrail: ScheduleKeyDeletion | Any event | SNS → Security team (CRITICAL) |
| **MSK Broker Down** | MSK: OfflinePartitionsCount | > 0 for 5 min | SNS → Platform team |
| **DynamoDB Throttling** | DynamoDB: UserErrors | > 10 in 1 min | SNS → DevOps |
| **SQS DLQ Depth** | SQS: ApproximateNumberOfMessagesVisible | > 10 | SNS → DevOps |

### AWS Config Rules

| Rule | Purpose | Remediation |
|------|---------|-------------|
| **s3-bucket-public-read-prohibited** | Prevent public S3 buckets | Auto-remediate: Block public access |
| **s3-bucket-ssl-requests-only** | Enforce HTTPS for S3 | Auto-remediate: Update bucket policy |
| **dynamodb-table-encrypted-kms** | Ensure DynamoDB encryption | Alert only (no auto-fix) |
| **lambda-inside-vpc** | Ensure Lambda in VPC (for MSK access) | Alert only |
| **iam-policy-no-statements-with-admin-access** | Prevent wildcard IAM policies | Alert only |
| **cloudtrail-enabled** | Ensure CloudTrail logging | Auto-remediate: Enable CloudTrail |

### AWS GuardDuty (Optional)

**Threat Detection**:
- Unusual API calls (e.g., GetObject from unknown IP)
- Compromised IAM credentials
- Cryptocurrency mining (in Lambda)
- Data exfiltration (large S3 downloads)

**Cost**: $0.50/GB of CloudTrail logs analyzed (~$10-20/month)

### Security Incident Response

**Severity Levels**:
- **P1 (Critical)**: Data breach, KMS key compromised → 15-min response
- **P2 (High)**: Unauthorized access, Lambda code injection → 1-hour response
- **P3 (Medium)**: Failed login attempts, CloudTrail disabled → 4-hour response
- **P4 (Low)**: Non-critical config drift → 24-hour response

**Incident Playbook**:
1. **Detect**: GuardDuty alert → SNS → PagerDuty
2. **Triage**: Security engineer reviews CloudTrail logs
3. **Contain**: Disable compromised IAM user/role, rotate keys
4. **Investigate**: X-Ray traces, CloudWatch Logs Insights
5. **Eradicate**: Patch vulnerability, update IAM policies
6. **Recover**: Restore from backup if needed
7. **Post-Mortem**: Document root cause, update runbook

---

## Security Checklist (Pre-Production)

- [ ] All S3 buckets have SSE-KMS enabled
- [ ] S3 Block Public Access enabled on all buckets
- [ ] S3 bucket policies deny unencrypted uploads
- [ ] DynamoDB encryption at rest enabled
- [ ] MSK encryption at rest and in transit enabled
- [ ] CloudTrail enabled with log file validation
- [ ] CloudWatch log groups encrypted with KMS
- [ ] IAM roles follow least privilege (no wildcards in production)
- [ ] MFA enforced for all human users
- [ ] VPC endpoints configured for S3, DynamoDB, Secrets Manager
- [ ] Security groups restrict MSK access to Lambda only
- [ ] Secrets Manager rotation enabled for Kafka credentials
- [ ] API Gateway rate limiting configured (prevent DDoS)
- [ ] WAF rules active on API Gateway (SQL injection, XSS)
- [ ] AWS Config rules enabled and compliant
- [ ] GuardDuty enabled (optional but recommended)
- [ ] SNS alerts configured for security events
- [ ] Incident response playbook documented

---

## Audit & Compliance Reports

### Quarterly Security Review

1. **IAM Access Review**:
   - Run AWS Access Analyzer
   - Review unused IAM roles/users
   - Verify MFA enabled for all console users

2. **Encryption Audit**:
   - AWS Config compliance report: "All S3 buckets encrypted?"
   - KMS key rotation status
   - TLS version audit (no TLS 1.0/1.1)

3. **Log Analysis**:
   - CloudTrail logs: Any unauthorized API calls?
   - GuardDuty findings: Any high-severity threats?
   - CloudWatch Logs Insights: Any suspicious Lambda errors?

4. **Vulnerability Scan**:
   - Lambda dependency scan (Dependabot)
   - ECR image scan (AWS Inspector)
   - API Gateway penetration test (manual or Burp Suite)

### Annual Compliance Audit (SOC 2)

- **Evidence Collection**:
  - Export CloudTrail logs for past 12 months
  - IAM policy screenshots
  - Config compliance reports
  - Incident response records

- **Auditor Access**:
  - Create read-only IAM role for auditor
  - Grant access to CloudTrail, Config, CloudWatch (no write)

---

## Security Best Practices Summary

✅ **Encryption**: At rest (KMS) + in transit (TLS 1.2+)  
✅ **Least Privilege**: IAM roles scoped to specific resources  
✅ **Network Isolation**: VPC private subnets, security groups, VPC endpoints  
✅ **Monitoring**: CloudTrail, CloudWatch, GuardDuty, Config  
✅ **Secrets Management**: Secrets Manager with 90-day rotation  
✅ **Compliance**: GDPR 7-day deletion, SOC 2 controls  
✅ **Incident Response**: 15-minute P1 response time, documented playbook  

---

**Document Version**: 1.0  
**Last Updated**: June 28, 2026  
**Owner**: Security Team
