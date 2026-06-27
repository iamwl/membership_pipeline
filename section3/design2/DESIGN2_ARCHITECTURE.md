# Design 2: Cloud Image Processing Infrastructure

## Executive Summary

This document presents a comprehensive cloud architecture for an image processing platform that handles uploads via both a web API and Kafka stream, processes images with custom code, maintains 7-day data retention, and provides Business Intelligence capabilities. The design prioritizes security, scalability, cost optimization, and operational excellence.

**Cloud Provider**: Amazon Web Services (AWS)  
**Architecture Pattern**: Event-Driven, Serverless-First  
**Key Technologies**: S3, Lambda, ECS Fargate, Kafka (MSK), Athena, QuickSight

---

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         INGESTION LAYER                                      │
│                                                                              │
│  ┌─────────────────┐           ┌──────────────────────────────────────┐   │
│  │   Web API       │           │   Kafka Stream (MSK)                 │   │
│  │  (API Gateway)  │           │  - Managed Apache Kafka              │   │
│  │                 │           │  - Multi-AZ deployment               │   │
│  │  + JWT Auth     │           │  - Auto-scaling                      │   │
│  │  + Rate Limit   │           │  - Engineers manage stream           │   │
│  └────────┬────────┘           └───────────────┬──────────────────────┘   │
│           │                                     │                           │
│           │ POST /upload                        │ Stream Events             │
└───────────┼─────────────────────────────────────┼───────────────────────────┘
            │                                     │
            ▼                                     ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                    SECURITY & VALIDATION LAYER                               │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │  AWS Lambda (Validator)                                             │    │
│  │  - Virus scan (ClamAV)                                             │    │
│  │  - File type validation                                            │    │
│  │  - Size limits (max 50MB)                                          │    │
│  │  - Metadata extraction                                             │    │
│  └────────────────────────────────┬───────────────────────────────────┘    │
│                                   │                                         │
│                         Valid Images│Invalid → Dead Letter Queue            │
└───────────────────────────────────┼─────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                       STORAGE LAYER (Primary)                                │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │  Amazon S3 (Raw Images Bucket)                                      │    │
│  │  ┌──────────────────────────────────────────────────────────────┐  │    │
│  │  │  • Versioning: Enabled                                        │  │    │
│  │  │  • Encryption: AES-256 (SSE-S3) at rest                      │  │    │
│  │  │  • TLS 1.2+ for data in transit                              │  │    │
│  │  │  • Lifecycle: Delete after 7 days                            │  │    │
│  │  │  • Access Logging: Enabled                                   │  │    │
│  │  │  • Public Access: BLOCKED                                    │  │    │
│  │  └──────────────────────────────────────────────────────────────┘  │    │
│  │                                                                      │    │
│  │  Folder Structure: s3://bucket/YYYY/MM/DD/HH/{timestamp}_{uuid}.jpg │    │
│  └─────────────────────────────┬────────────────────────────────────────┘  │
│                                │                                            │
│                                │ S3 Event Trigger                           │
└────────────────────────────────┼────────────────────────────────────────────┘
                                 │
                                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                      PROCESSING LAYER                                        │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │  Amazon SQS (Processing Queue)                                      │    │
│  │  - Decouples storage from processing                                │    │
│  │  - Dead Letter Queue for failed jobs                                │    │
│  │  - Visibility timeout: 5 minutes                                    │    │
│  └────────────────────┬───────────────────────────────────────────────┘    │
│                       │                                                     │
│                       │ Poll Messages                                       │
│                       ▼                                                     │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │  ECS Fargate (Processing Containers)                                │    │
│  │  ┌──────────────────────────────────────────────────────────────┐  │    │
│  │  │  • Docker containers with custom processing code             │  │    │
│  │  │  • Auto-scaling: 2-100 tasks                                 │  │    │
│  │  │  • CPU: 1 vCPU, Memory: 2GB per task                         │  │    │
│  │  │  • ECR for image storage                                     │  │    │
│  │  │  • IAM role with minimal permissions                         │  │    │
│  │  │  • CloudWatch Logs for monitoring                            │  │    │
│  │  └──────────────────────────────────────────────────────────────┘  │    │
│  │                                                                      │    │
│  │  Alternative: AWS Lambda (for lightweight processing)               │    │
│  │  - Serverless, no container management                              │    │
│  │  - 15-minute max execution time                                     │    │
│  │  - Cost-effective for variable workloads                            │    │
│  └─────────────────────┬────────────────────────────────────────────────┘  │
│                        │                                                    │
│                        │ Write Results                                      │
└────────────────────────┼────────────────────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                    PROCESSED DATA STORAGE                                    │
│                                                                              │
│  ┌───────────────────────────────────────────┐  ┌──────────────────────┐   │
│  │  S3 (Processed Images)                    │  │  DynamoDB            │   │
│  │  - Processed/transformed images           │  │  - Image metadata    │   │
│  │  - Lifecycle: Delete after 7 days         │  │  - Processing status │   │
│  │  - Encryption: SSE-S3                     │  │  - TTL: 7 days      │   │
│  └────────────────┬──────────────────────────┘  └──────┬───────────────┘   │
│                   │                                     │                   │
│                   └─────────────┬───────────────────────┘                   │
│                                 │                                           │
└─────────────────────────────────┼───────────────────────────────────────────┘
                                  │
                                  ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                  BUSINESS INTELLIGENCE LAYER                                 │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │  Data Lake (S3)                                                      │    │
│  │  - Partitioned by date: /year=2026/month=06/day=27/                 │    │
│  │  - Parquet format for efficient querying                            │    │
│  │  - AWS Glue Crawler for schema discovery                            │    │
│  └──────────────────────────────┬───────────────────────────────────────┘  │
│                                  │                                          │
│                                  ▼                                          │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │  AWS Glue Data Catalog                                              │    │
│  │  - Central metadata repository                                      │    │
│  │  - Schema versioning                                                │    │
│  │  - Partition management                                             │    │
│  └──────────────────────────────┬───────────────────────────────────────┘  │
│                                  │                                          │
│                                  ▼                                          │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │  Amazon Athena (SQL Query Engine)                                   │    │
│  │  - Serverless, pay-per-query                                        │    │
│  │  - Standard SQL interface                                           │    │
│  │  - Query optimization with partitioning                             │    │
│  └──────────────────────────────┬───────────────────────────────────────┘  │
│                                  │                                          │
│                                  ▼                                          │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │  Amazon QuickSight (BI Dashboards)                                  │    │
│  │  - Interactive dashboards                                           │    │
│  │  - Row-level security                                               │    │
│  │  - Embedded analytics capability                                    │    │
│  │  - ML-powered insights                                              │    │
│  └────────────────────────────────────────────────────────────────────┘    │
│                                                                              │
└──────────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────────┐
│                      CROSS-CUTTING CONCERNS                                  │
│                                                                              │
│  ┌─────────────────┐  ┌──────────────┐  ┌──────────────┐  ┌─────────────┐ │
│  │ IAM & Security  │  │ CloudWatch   │  │ CloudTrail   │  │   KMS       │ │
│  │ - Least privilege│  │ - Metrics    │  │ - Audit logs │  │ - Key mgmt  │ │
│  │ - RBAC          │  │ - Alarms     │  │ - Compliance │  │ - Encryption │ │
│  └─────────────────┘  └──────────────┘  └──────────────┘  └─────────────┘ │
│                                                                              │
│  ┌─────────────────┐  ┌──────────────┐  ┌──────────────┐  ┌─────────────┐ │
│  │ VPC            │  │ WAF          │  │ Backup       │  │ Cost        │ │
│  │ - Network      │  │ - API protect│  │ - S3 replica │  │ - Budget    │ │
│  │   isolation    │  │ - DDoS protect│  │ - DR ready   │  │ - Optimizer │ │
│  └─────────────────┘  └──────────────┘  └──────────────┘  └─────────────┘ │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Data Flow

### 1. **Ingestion Flow**

```
User Upload (API) ────┐
                      ├──> API Gateway ──> Lambda (Validator) ──> S3 (Raw)
Kafka Stream ─────────┘
```

**Step-by-Step:**

1. **Web API Path:**
   - User authenticates via JWT
   - POST request to API Gateway endpoint
   - Rate limiting applied (100 req/min per user)
   - Lambda validates file (virus scan, type, size)
   - Upload to S3 with metadata tags

2. **Kafka Stream Path:**
   - Engineers produce messages to Kafka topic
   - Lambda consumer reads from Kafka (MSK)
   - Same validation pipeline
   - Upload to S3

### 2. **Processing Flow**

```
S3 Event ──> SQS Queue ──> ECS Fargate ──> Process ──> S3 (Processed) + DynamoDB
```

**Step-by-Step:**

1. S3 triggers event notification on new object
2. SQS receives message (decoupling)
3. ECS Fargate tasks poll SQS
4. Container pulls image from S3
5. Custom processing code executes
6. Results written to:
   - Processed images → S3
   - Metadata → DynamoDB
7. Original message deleted from SQS

### 3. **Analytics Flow**

```
DynamoDB Stream ──> Lambda ──> S3 (Parquet) ──> Glue Crawler ──> Athena ──> QuickSight
```

**Step-by-Step:**

1. DynamoDB Stream captures all changes
2. Lambda transforms to Parquet format
3. Writes to S3 data lake (partitioned)
4. Glue Crawler discovers schema
5. Analysts query via Athena
6. Dashboards in QuickSight

### 4. **Retention Flow**

```
Day 7 ──> S3 Lifecycle Rule ──> Objects Deleted
         DynamoDB TTL ──> Records Deleted
```

**Automated cleanup via:**
- S3 Lifecycle policies
- DynamoDB Time-To-Live (TTL)

---

## Component Details

### 1. Ingestion Layer

#### API Gateway (REST API)

**Configuration:**
- Endpoint: `https://api.example.com/v1/images/upload`
- Authentication: AWS Cognito (JWT tokens)
- Rate Limiting: 100 requests/minute per API key
- Request Size: Max 50MB
- CORS: Enabled for web applications
- Logging: CloudWatch Logs (full request/response)

**Security:**
- TLS 1.2+ enforced
- AWS WAF attached (SQL injection, XSS protection)
- API keys required
- Usage plans for quota management

#### Amazon MSK (Managed Kafka)

**Configuration:**
- Cluster: 3 brokers across 3 AZs
- Instance Type: kafka.m5.large
- Storage: 1TB per broker
- Replication Factor: 3
- Topic: `image-uploads`
- Retention: 7 days (matches data retention)

**Security:**
- VPC isolation (private subnets)
- Encryption in transit (TLS)
- Encryption at rest (AWS KMS)
- IAM authentication for access control
- Security groups restrict access

**Why MSK?**
- Fully managed (AWS handles patches, scaling)
- High availability (Multi-AZ)
- Integrates with Lambda for consumption
- Engineers retain full control over topics

### 2. Storage Layer

#### Amazon S3 Buckets

**Raw Images Bucket:** `company-raw-images-prod`

```
Configuration:
- Versioning: Enabled
- Encryption: SSE-S3 (AES-256)
- Lifecycle Rules:
  * Delete objects after 7 days
  * Delete incomplete multipart uploads after 1 day
- Object Lock: Disabled (allows deletion)
- Public Access: BLOCKED
- Access Logging: Enabled → audit bucket
- Event Notifications: Enabled → SQS
- Replication: Enabled → DR region (optional)
```

**Processed Images Bucket:** `company-processed-images-prod`

```
Configuration:
- Same as raw bucket
- Lifecycle: 7 days
- Intelligent-Tiering: Enabled (cost optimization)
```

**Data Lake Bucket:** `company-analytics-data-lake`

```
Configuration:
- Lifecycle: 30 days (longer retention for analytics)
- Format: Apache Parquet (columnar)
- Partitioning: /year=YYYY/month=MM/day=DD/
- Compression: Snappy
- Encryption: SSE-KMS (customer-managed key)
```

**Cost Optimization:**
- Use S3 Intelligent-Tiering for variable access patterns
- Lifecycle transitions: Standard → IA → Glacier
- Compress images before storage
- Use S3 Select for partial retrievals

#### Amazon DynamoDB

**Table:** `ImageMetadata`

```
Partition Key: ImageId (UUID)
Sort Key: UploadTimestamp
TTL Attribute: ExpiryTime (7 days from upload)

Attributes:
- ImageId (String)
- UploadTimestamp (Number, Unix timestamp)
- SourceType (String: "api" | "kafka")
- UserId (String)
- FileName (String)
- FileSize (Number, bytes)
- MimeType (String)
- S3Key (String)
- ProcessingStatus (String: "pending" | "processing" | "completed" | "failed")
- ProcessedAt (Number, Unix timestamp)
- Metadata (Map: custom key-value pairs)
- ExpiryTime (Number, TTL attribute)

Global Secondary Indexes:
1. UserId-UploadTimestamp-index (query by user)
2. ProcessingStatus-UploadTimestamp-index (query by status)

Configuration:
- Billing Mode: Pay-per-request (on-demand)
- Point-in-time Recovery: Enabled
- Encryption: AWS owned CMK
- DynamoDB Streams: Enabled (for analytics pipeline)
```

**Why DynamoDB?**
- Serverless, scales automatically
- Single-digit millisecond latency
- TTL for automatic deletion
- Streams for change data capture
- Cost-effective for metadata storage

### 3. Processing Layer

#### Amazon ECS Fargate

**Cluster Configuration:**
```
Name: image-processing-cluster
Launch Type: Fargate (serverless containers)
VPC: Private subnets (no direct internet)
NAT Gateway: For pulling Docker images from ECR
```

**Task Definition:**
```
Family: image-processor
CPU: 1024 (1 vCPU)
Memory: 2048 MB (2 GB)
Network Mode: awsvpc
Requires Compatibilities: FARGATE

Container:
  Name: processor
  Image: {account}.dkr.ecr.{region}.amazonaws.com/image-processor:latest
  Essential: true
  Environment:
    - AWS_REGION
    - S3_RAW_BUCKET
    - S3_PROCESSED_BUCKET
    - DYNAMODB_TABLE
  Secrets (from Secrets Manager):
    - API_KEYS
    - THIRD_PARTY_CREDENTIALS
  LogConfiguration:
    LogDriver: awslogs
    Options:
      awslogs-group: /ecs/image-processor
      awslogs-region: us-east-1
      awslogs-stream-prefix: ecs
```

**Auto Scaling:**
```
Target Tracking:
- Metric: SQS Queue Depth
- Target: 10 messages per task
- Scale-out: Add task if queue > 100 messages
- Scale-in: Remove task if queue < 10 messages
- Min Tasks: 2
- Max Tasks: 100
- Cooldown: 60 seconds
```

**Why ECS Fargate?**
- No server management
- Isolated execution environment
- Easy to deploy custom processing code
- Pay only for compute time used
- Auto-scaling based on queue depth

**Alternative: AWS Lambda**
- Use for lightweight processing (< 15 min)
- Lower cost for variable workloads
- No container management needed
- 10GB memory limit
- Built-in retry logic

#### Amazon SQS

**Queue:** `image-processing-queue`

```
Configuration:
- Type: Standard (high throughput)
- Visibility Timeout: 300 seconds (5 minutes)
- Message Retention: 4 days
- Max Message Size: 256 KB (S3 key only, not image)
- Receive Message Wait Time: 20 seconds (long polling)
- Dead Letter Queue: Enabled (max 3 retries)

Dead Letter Queue: image-processing-dlq
- Investigate failed processing jobs
- Alert on DLQ depth > 10
- Manual reprocessing or analysis
```

**Why SQS?**
- Decouples storage from processing
- Built-in retry mechanism
- Scales automatically
- Dead letter queue for failed jobs
- No message loss

### 4. Business Intelligence Layer

#### AWS Glue

**Data Catalog:**
```
Database: image_analytics
Tables:
  - image_metadata (from DynamoDB export)
  - processing_logs (from CloudWatch export)
  - user_activity (aggregated)

Crawler: daily-metadata-crawler
- Schedule: Daily at 2 AM UTC
- Update existing tables
- Add new partitions
```

**ETL Jobs (Optional):**
- Transform DynamoDB JSON to Parquet
- Aggregate daily/hourly stats
- Join metadata with logs

#### Amazon Athena

**Workgroup:** `analytics-workgroup`

```
Configuration:
- Query Result Location: s3://company-athena-results/
- Encryption: SSE-S3
- Per-query Data Scanned Limit: 1 TB
- Engine Version: Athena engine version 3

Sample Queries:
1. Daily upload count:
   SELECT date, COUNT(*) as uploads
   FROM image_metadata
   WHERE year = '2026' AND month = '06'
   GROUP BY date
   ORDER BY date DESC;

2. Processing success rate:
   SELECT
     processing_status,
     COUNT(*) as count,
     ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) as percentage
   FROM image_metadata
   GROUP BY processing_status;

3. Top users by upload volume:
   SELECT userid, COUNT(*) as uploads, SUM(filesize) as total_bytes
   FROM image_metadata
   WHERE upload_timestamp >= unix_timestamp(current_date - interval '7' day)
   GROUP BY userid
   ORDER BY total_bytes DESC
   LIMIT 10;
```

**Cost Optimization:**
- Partition data by date
- Use Parquet format (10x less data scanned)
- Compress data with Snappy
- Use LIMIT in queries
- Cache frequent query results

#### Amazon QuickSight

**Dashboards:**

1. **Operations Dashboard**
   - Upload volume (hourly, daily, weekly)
   - Processing latency (P50, P95, P99)
   - Error rate by error type
   - Queue depth over time

2. **User Analytics Dashboard**
   - Top users by upload count
   - User growth over time
   - Geographic distribution (if available)
   - Device/browser breakdown

3. **Cost Dashboard**
   - S3 storage costs
   - Data transfer costs
   - Compute costs (ECS, Lambda)
   - Total cost per image processed

**Features:**
- Auto-refresh every hour
- Email alerts on anomalies
- Row-level security by user role
- Embedded dashboards in web app

---

## Security Implementation

### 1. **Securing Access** 🔒

#### Identity & Access Management (IAM)

**Principle: Least Privilege**

```
Role: api-gateway-execution-role
Permissions:
  - logs:CreateLogGroup
  - logs:CreateLogStream
  - logs:PutLogEvents
  - lambda:InvokeFunction

Role: lambda-validator-role
Permissions:
  - s3:PutObject (specific bucket only)
  - s3:PutObjectTagging
  - dynamodb:PutItem
  - logs:*

Role: ecs-task-role
Permissions:
  - s3:GetObject (raw bucket)
  - s3:PutObject (processed bucket)
  - dynamodb:UpdateItem
  - sqs:ReceiveMessage
  - sqs:DeleteMessage

Role: analysts-role
Permissions:
  - athena:StartQueryExecution
  - athena:GetQueryExecution
  - athena:GetQueryResults
  - s3:GetObject (data lake bucket, read-only)
  - glue:GetDatabase
  - glue:GetTable
```

#### AWS Cognito (User Authentication)

```
User Pool: image-upload-users
- MFA: Optional (recommended for admins)
- Password Policy: Min 12 chars, mixed case, numbers, symbols
- Account Recovery: Email verification
- Token Expiration: 1 hour
- Refresh Token: 30 days

Identity Pool: federated-identities
- Supports: Google, Facebook, SAML (enterprise SSO)
- IAM roles assigned based on identity provider
```

#### VPC & Network Security

```
VPC: 10.0.0.0/16
  - Public Subnets: 10.0.1.0/24, 10.0.2.0/24 (NAT, ALB)
  - Private Subnets: 10.0.10.0/24, 10.0.11.0/24 (ECS, Lambda)
  - Database Subnets: 10.0.20.0/24, 10.0.21.0/24 (if needed)

Security Groups:
  - api-gateway-sg: Allow 443 from 0.0.0.0/0
  - ecs-tasks-sg: Allow egress to S3, DynamoDB (via VPC endpoints)
  - lambda-sg: Allow egress only

Network ACLs:
  - Default deny all
  - Explicit allow rules for required traffic

VPC Endpoints (PrivateLink):
  - S3 (Gateway endpoint, no cost)
  - DynamoDB (Gateway endpoint, no cost)
  - ECR (Interface endpoint, $0.01/hour)
  - Secrets Manager (Interface endpoint)
  - CloudWatch Logs (Interface endpoint)
```

**Benefits:**
- No internet gateway for private subnets
- All AWS service traffic stays within AWS network
- Reduced data transfer costs
- Enhanced security posture

### 2. **Data Security** 🛡️

#### Encryption at Rest

```
S3 Buckets:
  - Default: SSE-S3 (AES-256, AWS-managed keys)
  - Sensitive: SSE-KMS (customer-managed CMK)
  - Compliance: Client-side encryption before upload

DynamoDB:
  - Encryption: AWS owned CMK (default)
  - Option: Customer-managed CMK for compliance

EBS Volumes (ECS):
  - Encryption: Enabled by default
  - Key: AWS managed key

Backups:
  - All backups encrypted with same key as source
```

#### Encryption in Transit

```
API Gateway:
  - TLS 1.2+ only
  - Certificate: ACM (AWS Certificate Manager)

S3:
  - Enforce HTTPS only (bucket policy)
  - Deny HTTP requests

Kafka (MSK):
  - TLS enabled between brokers
  - TLS enabled for client connections

Internal Communication:
  - VPC endpoints use TLS
  - Service-to-service via PrivateLink
```

#### Bucket Policy (S3)

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyInsecureConnections",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": "arn:aws:s3:::company-raw-images-prod/*",
      "Condition": {
        "Bool": {
          "aws:SecureTransport": "false"
        }
      }
    },
    {
      "Sid": "DenyUnencryptedObjectUploads",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::company-raw-images-prod/*",
      "Condition": {
        "StringNotEquals": {
          "s3:x-amz-server-side-encryption": "AES256"
        }
      }
    }
  ]
}
```

### 3. **Monitoring & Auditing** 📊

#### AWS CloudWatch

**Metrics:**
- API Gateway: Request count, latency, errors (4xx, 5xx)
- Lambda: Invocations, duration, errors, throttles
- ECS: CPU utilization, memory utilization, task count
- SQS: Messages sent, received, deleted, queue depth
- S3: Bucket size, number of objects, requests

**Alarms:**
```
Critical:
  - ECS task failures > 5 in 5 minutes
  - SQS DLQ depth > 10
  - API Gateway 5xx error rate > 5%
  - Lambda concurrent executions > 900 (approaching limit)

Warning:
  - S3 bucket size > 80% of expected
  - Processing latency > P99 threshold
  - Cost anomaly detected
```

**Dashboards:**
- Real-time operational metrics
- 7-day trends
- Cost breakdown
- Security events

#### AWS CloudTrail

```
Trail: company-audit-trail
- Enabled: All regions
- Management Events: Read/Write
- Data Events: S3 object-level logging
- Insight Events: Enabled (anomaly detection)
- Log File Validation: Enabled
- KMS Encryption: Enabled
- S3 Bucket: company-cloudtrail-logs (separate account for security)

Alerts:
  - Root account usage
  - IAM policy changes
  - Security group modifications
  - S3 bucket policy changes
  - Failed authentication attempts (> 5 in 1 hour)
```

#### AWS GuardDuty

- Threat detection for AWS accounts
- Machine learning-based anomaly detection
- Monitors CloudTrail, VPC Flow Logs, DNS logs
- Alerts on:
  - Unusual API activity
  - Compromised EC2 instances
  - Reconnaissance activity
  - Crypto-mining attempts

### 4. **Compliance & Governance** 📜

#### AWS Config

```
Rules:
  - s3-bucket-public-read-prohibited
  - s3-bucket-public-write-prohibited
  - s3-bucket-ssl-requests-only
  - encrypted-volumes
  - iam-password-policy
  - mfa-enabled-for-iam-console-access
  - root-account-mfa-enabled

Conformance Pack: CIS AWS Foundations Benchmark
```

#### AWS Backup

```
Backup Plan: daily-backup-plan
- Frequency: Daily at 2 AM UTC
- Retention: 7 days
- Resources:
  - DynamoDB tables
  - EFS (if used)
- Vault: encrypted with KMS
- Cross-region copy: Optional (DR)
```

---

## Scalability & Performance

### 1. **Auto-Scaling** 📈

#### ECS Fargate Auto Scaling

```
Service: image-processor-service
Min Tasks: 2
Max Tasks: 100
Target Tracking:
  - Metric: SQS ApproximateNumberOfMessagesVisible
  - Target: 10 messages per task
  - Scale-out cooldown: 60 seconds
  - Scale-in cooldown: 300 seconds (5 minutes)

Example:
- 100 messages in queue → 10 tasks
- 1000 messages → 100 tasks (max)
- 5 messages → 2 tasks (min, for availability)
```

#### API Gateway Throttling

```
Default: 10,000 requests/second per region
Burst: 5,000 requests/second

Per-user limits (via Usage Plans):
  - Free Tier: 100 requests/minute, 10,000/month
  - Pro Tier: 1,000 requests/minute, 1M/month
  - Enterprise: Custom limits
```

#### Lambda Concurrency

```
Reserved Concurrency: 100 (prevents runaway costs)
Provisioned Concurrency: 10 (for latency-sensitive functions)

Example:
- Validator Lambda: 100 reserved, 10 provisioned
- Kafka Consumer Lambda: 50 reserved
```

### 2. **Performance Optimization** ⚡

#### Caching Strategy

```
API Gateway:
  - Response caching: 300 seconds (5 minutes)
  - Cache key: API key + request parameters
  - Cache capacity: 6.1 GB

CloudFront (optional):
  - CDN for processed images
  - Edge locations worldwide
  - TTL: 86400 seconds (24 hours)
  - Geo-restriction: Configurable
```

#### Query Optimization

```
DynamoDB:
  - Use batch operations (BatchGetItem, BatchWriteItem)
  - Project only needed attributes
  - Use sparse indexes for optional attributes

Athena:
  - Partition by date (year, month, day)
  - Use Parquet format (columnar)
  - Compress with Snappy
  - LIMIT clauses in queries
  - Avoid SELECT *
```

#### Data Transfer Optimization

```
S3:
  - Use S3 Transfer Acceleration for long-distance uploads
  - Multipart upload for files > 100 MB
  - S3 Select for partial object retrieval

Cross-Region:
  - VPC Peering instead of internet
  - PrivateLink for AWS services
  - Compress data before transfer
```

### 3. **Cost Optimization** 💰

#### S3 Cost Reduction

```
Lifecycle Policies:
  Day 0-7: S3 Standard
  (then delete per compliance)

Intelligent-Tiering:
  - Automatically moves objects between tiers
  - Frequent Access → Infrequent Access → Archive
  - No retrieval fees
  - Small monitoring fee

Compression:
  - JPEG: Already compressed, don't re-compress
  - PNG: Use zopfli compression
  - Save ~30-50% storage costs
```

#### Compute Cost Optimization

```
ECS Fargate:
  - Right-size containers (1 vCPU, 2 GB adequate for image processing)
  - Use Fargate Spot (70% cheaper) for non-time-sensitive jobs
  - Scale to zero during off-hours (if applicable)

Lambda:
  - Adjust memory (affects CPU allocation)
  - Optimize code for faster execution
  - Use ARM (Graviton2) processors (20% cheaper)

Cost Comparison:
  - Lambda: $0.0000166667 per GB-second
  - Fargate: $0.04048 per vCPU/hour + $0.004445 per GB/hour
  - Fargate Spot: ~$0.01416 per vCPU/hour (65% savings)
```

#### Data Transfer Cost Reduction

```
VPC Endpoints:
  - S3 Gateway: FREE
  - DynamoDB Gateway: FREE
  - Save ~$0.09/GB in data transfer fees

Regional Considerations:
  - Keep all resources in same region
  - Use CloudFront for global distribution
  - PrivateLink for cross-account access
```

#### Monitoring & Budgets

```
AWS Cost Explorer:
  - Daily cost monitoring
  - Cost by service
  - Forecast spending

AWS Budgets:
  - Monthly budget: $5,000
  - Alert at 80% ($4,000)
  - Alert at 100% ($5,000)
  - Alert at 120% ($6,000)

Cost Allocation Tags:
  - Environment: prod, staging, dev
  - Team: engineering, data, analytics
  - Project: image-processing
```

---

## High Availability & Disaster Recovery

### 1. **High Availability** 🏥

#### Multi-AZ Deployment

```
All services deployed across 3 Availability Zones:
  - ECS Fargate: Tasks distributed
  - MSK: 3 brokers in 3 AZs
  - DynamoDB: Multi-AZ by default
  - S3: Multi-AZ by default

Load Balancing:
  - API Gateway: Global service, HA by default
  - ECS Service: ALB distributes traffic
  - SQS: Distributed queue, no single point of failure
```

#### Health Checks

```
ECS Tasks:
  - Health Check: HTTP /health endpoint
  - Interval: 30 seconds
  - Timeout: 5 seconds
  - Unhealthy Threshold: 3 consecutive failures
  - Action: Stop and restart task

Lambda:
  - Built-in retry (up to 2 retries)
  - Dead Letter Queue for failures
  - CloudWatch alarms on errors

API Gateway:
  - CloudWatch alarms on 5xx errors
  - Automatic failover to healthy regions (if multi-region)
```

#### Redundancy

```
Data:
  - S3: 99.999999999% (11 9's) durability
  - DynamoDB: Multi-AZ replication
  - Kafka: Replication factor 3

Compute:
  - Min 2 ECS tasks always running
  - Lambda: Multiple concurrent executions
  - API Gateway: Multiple edge locations

Network:
  - Multiple subnets per AZ
  - NAT Gateway in each AZ
  - VPC endpoints in each AZ
```

### 2. **Disaster Recovery** 🌪️

#### Backup Strategy

```
S3:
  - Versioning: Enabled (accidental deletion recovery)
  - Cross-Region Replication: To DR region (us-west-2)
  - MFA Delete: Enabled for production buckets

DynamoDB:
  - Point-in-Time Recovery: Enabled (35 days)
  - On-Demand Backup: Daily automated backups
  - Cross-Region Replication: To DR region (optional)

AWS Backup:
  - Centralized backup management
  - Daily snapshots
  - 7-day retention
  - Cross-region copy
```

#### Disaster Recovery Plan

**RPO (Recovery Point Objective):** 1 hour  
**RTO (Recovery Time Objective):** 4 hours

**DR Strategy: Pilot Light**

```
Primary Region: us-east-1 (N. Virginia)
DR Region: us-west-2 (Oregon)

DR Region Components:
  - S3: Cross-region replication (continuous)
  - DynamoDB: Global Tables (optional, adds cost)
  - Lambda: Deployed but inactive
  - ECS: Cluster ready, 0 tasks
  - CloudFormation: Infrastructure as Code ready

Failover Procedure:
  1. Detect outage (CloudWatch alarms, Route53 health checks)
  2. Update Route53 DNS to point to DR region
  3. Scale ECS tasks in DR region (2 → 10)
  4. Verify Lambda functions
  5. Test end-to-end flow
  6. Notify stakeholders

Failback Procedure:
  1. Verify primary region is healthy
  2. Sync data from DR to primary
  3. Update Route53 back to primary
  4. Scale down DR region resources
```

#### Testing

```
Schedule:
  - DR drill: Quarterly
  - Backup restoration test: Monthly
  - Chaos engineering: Monthly (using AWS Fault Injection Simulator)

Metrics:
  - Time to detect outage: < 5 minutes
  - Time to initiate failover: < 30 minutes
  - Time to full recovery: < 4 hours
```

---

## Maintenance & Operations

### 1. **Container Management** 🐳

#### ECR (Elastic Container Registry)

```
Repository: image-processor
- Image scanning: On push
- Tag mutability: Immutable
- Lifecycle policy:
  * Keep last 10 images with tag "latest"
  * Keep images from last 7 days
  * Delete untagged images after 1 day
- Encryption: AES-256
- Replication: To DR region
```

#### CI/CD Pipeline

```
GitHub/GitLab → AWS CodePipeline → CodeBuild → ECR → ECS

Stages:
  1. Source: Git push to main branch
  2. Build:
     - Run unit tests
     - Build Docker image
     - Scan for vulnerabilities (Snyk, Trivy)
     - Push to ECR
  3. Deploy:
     - Update ECS task definition
     - Rolling update (Blue/Green deployment)
     - Health check verification
     - Rollback on failure

Approval Gates:
  - Manual approval for production deployments
  - Automated for staging
```

### 2. **Monitoring & Alerting** 📡

#### CloudWatch Dashboards

**Operations Dashboard:**
- API request rate (requests/minute)
- Processing latency (P50, P95, P99)
- Error rate (4xx, 5xx)
- Queue depth (SQS)
- Task count (ECS)
- Lambda invocations

**Cost Dashboard:**
- Daily spend by service
- Month-to-date spend
- Forecast vs. budget
- Cost per image processed

**Security Dashboard:**
- Failed authentication attempts
- IAM policy changes
- Security group modifications
- GuardDuty findings

#### CloudWatch Alarms

```
Critical (PagerDuty):
  - ECS task failure rate > 20%
  - API Gateway 5xx rate > 5%
  - SQS DLQ depth > 10
  - Processing latency > 5 minutes (P95)

Warning (Email):
  - ECS CPU > 80%
  - Queue depth > 1000
  - Cost exceeds budget by 10%
  - Lambda concurrent executions > 80% of limit

Info (Slack):
  - New image processing completed
  - Daily summary report
  - Cost optimization recommendations
```

### 3. **Logging Strategy** 📝

#### Log Aggregation

```
CloudWatch Log Groups:
  - /aws/api-gateway/image-api
  - /aws/lambda/image-validator
  - /ecs/image-processor
  - /aws/msk/image-uploads

Log Retention:
  - Production: 30 days
  - Staging: 7 days
  - Development: 3 days

Log Insights Queries:
  1. Find errors:
     fields @timestamp, @message
     | filter @message like /ERROR/
     | sort @timestamp desc

  2. Processing latency:
     fields @timestamp, duration
     | stats avg(duration), max(duration), min(duration)

  3. Top users by upload count:
     fields userId
     | stats count() by userId
     | sort count() desc
```

#### Log Export

```
S3 Export:
  - Automated daily export to S3
  - Compress with gzip
  - Partition by date
  - Lifecycle: Glacier after 90 days

Athena Queries:
  - Query logs directly from S3
  - No need to load into database
  - SQL interface for log analysis
```

### 4. **Security Maintenance** 🔐

#### Patch Management

```
ECS Fargate:
  - AWS manages host OS patches
  - Update Docker base images monthly
  - Scan images for vulnerabilities
  - Automate updates via CI/CD

Lambda:
  - AWS manages runtime patches
  - Update Lambda runtimes yearly (or when deprecated)
  - Monitor AWS announcements

MSK:
  - AWS manages Kafka patches
  - Schedule maintenance windows (weekly, 2 AM UTC)
```

#### Vulnerability Scanning

```
AWS Inspector:
  - Scan ECS containers
  - Schedule: Weekly
  - Report: Critical and High severity findings
  - Auto-remediate: Rebuild and redeploy containers

Third-Party Tools:
  - Snyk: Container scanning in CI/CD
  - Trivy: Open-source scanner
  - Checkov: Infrastructure as Code scanning
```

#### Access Reviews

```
Quarterly:
  - Review IAM roles and policies
  - Remove unused users and roles
  - Audit CloudTrail logs
  - Review security group rules
  - Check S3 bucket policies

Automated:
  - AWS Access Analyzer: Identify unintended access
  - AWS Config: Compliance checks
  - GuardDuty: Threat detection
```

---

## Assumptions

1. **Image Volume:**
   - Average: 10,000 images/day
   - Peak: 50,000 images/day
   - Average size: 5 MB per image

2. **Processing Requirements:**
   - Processing time: 10-60 seconds per image
   - CPU-intensive (resize, compress, analyze)
   - No GPU required

3. **User Base:**
   - Initial: 1,000 active users
   - Growth: 20% per quarter
   - Geographic: Primarily US and Europe

4. **Compliance:**
   - GDPR compliance required (7-day deletion)
   - SOC 2 Type II compliance target
   - No PII in images

5. **Budget:**
   - Initial: $5,000/month
   - Willing to scale with usage
   - Cost per image target: $0.05

6. **Operations:**
   - 2 engineers for infrastructure
   - 3 data engineers for Kafka/pipelines
   - 2 data analysts for BI
   - On-call rotation for incidents

7. **Growth:**
   - 10x scale within 2 years
   - Multi-region expansion possible
   - New features: Video processing (future)

---

## Cost Estimate

**Monthly Cost Breakdown (10,000 images/day):**

```
S3 Storage:
  - Raw: 300,000 images × 5 MB × 7 days avg = 10.5 TB
  - Cost: $241/month ($0.023/GB)

Data Transfer:
  - Ingestion: 150 GB/day × 30 = 4.5 TB
  - Processing: 4.5 TB
  - Cost: ~$400/month ($0.09/GB out)

API Gateway:
  - 300,000 requests/day × 30 = 9M requests
  - Cost: $31/month ($3.50 per million)

Lambda:
  - Validator: 9M invocations × 500ms × 512MB = 2.3M GB-seconds
  - Cost: $38/month

ECS Fargate:
  - Average 10 tasks × 24 hours × 30 days
  - 1 vCPU ($0.04048/hr) + 2 GB ($0.004445/GB-hr)
  - Cost: $350/month

SQS:
  - 9M requests/month
  - Cost: $3.60/month ($0.40 per million)

DynamoDB:
  - 300K writes/day × $1.25 per million = $11.25/month
  - 1M reads/day × $0.25 per million = $7.50/month
  - Storage: 10 GB × $0.25/GB = $2.50/month
  - Cost: ~$21/month

MSK (Kafka):
  - 3 brokers × kafka.m5.large × $0.21/hr
  - Cost: $453/month

Athena:
  - 1 TB scanned/month × $5/TB
  - Cost: $5/month

QuickSight:
  - 5 users × $18/user (Standard Edition)
  - Cost: $90/month

CloudWatch:
  - Logs: 100 GB × $0.50/GB = $50/month
  - Metrics: Custom metrics $0.30 each × 100 = $30/month
  - Cost: ~$80/month

Data Transfer (VPC Endpoints):
  - Savings: ~$400/month (instead of NAT Gateway)

Total Estimated Monthly Cost: ~$1,700/month
Cost per Image: $0.057

With Reserved Instances & Savings Plans: ~$1,300/month
```

**Cost Optimization Opportunities:**
- Use Fargate Spot: Save 65% on compute
- Compress images: Save 30% on storage
- Reserved Capacity: Save 20-40% on MSK
- Intelligent-Tiering: Save 25% on S3
- **Potential Optimized Cost: ~$900/month ($0.03/image)**

---

## Implementation Phases

### Phase 1: MVP (Weeks 1-4)

✅ Core Components:
- API Gateway + Lambda validator
- S3 buckets (raw, processed)
- DynamoDB metadata table
- ECS Fargate (single task)
- Basic monitoring

✅ Deliverables:
- Working image upload API
- Basic processing pipeline
- 7-day retention
- CloudFormation templates

### Phase 2: Kafka Integration (Weeks 5-6)

✅ Components:
- MSK cluster setup
- Lambda Kafka consumer
- Engineer access and tooling
- Kafka monitoring

### Phase 3: Analytics (Weeks 7-8)

✅ Components:
- Glue Data Catalog
- Athena workgroup
- QuickSight dashboards
- DynamoDB Streams → S3 pipeline

### Phase 4: Production Hardening (Weeks 9-12)

✅ Enhancements:
- Multi-AZ deployment
- Auto-scaling policies
- DR region setup
- Security hardening
- Compliance audit
- Load testing

### Phase 5: Optimization (Ongoing)

✅ Continuous Improvement:
- Cost optimization
- Performance tuning
- Feature additions
- User feedback incorporation

---

## Conclusion

This architecture provides a **secure, scalable, and cost-effective** solution for image processing in the cloud. Key strengths:

✅ **Security:** Encryption, IAM, VPC isolation, audit logging  
✅ **Scalability:** Auto-scaling, serverless components, managed services  
✅ **Cost-Efficient:** Pay-per-use, spot instances, lifecycle policies  
✅ **Highly Available:** Multi-AZ, redundancy, health checks  
✅ **Maintainable:** Managed services, CI/CD, IaC  
✅ **Compliant:** 7-day retention, audit trails, GDPR-ready  

The architecture follows AWS Well-Architected Framework principles and is production-ready.

---

**Document Version**: 1.0.0  
**Last Updated**: 2026-06-27  
**Author**: Data Engineering Team  
**Status**: ✅ Ready for Review & Implementation
